library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity accelerometer is
  port (
    clk : in std_logic;
    rst_l : in std_logic;
    frame_done : in std_logic;
    GSENSOR_CS_N : out std_logic;
    GSENSOR_SCLK : out std_logic;
    GSENSOR_SDI  : out std_logic;
    GSENSOR_SDO  : in std_logic;
    paddle_pos : out unsigned(9 downto 0)
  );
end accelerometer ;

architecture arch of accelerometer is
    component SPI_Master_With_Single_CS is
        generic (
            SPI_MODE          : integer := 0;
            CLKS_PER_HALF_BIT : integer := 2;
            MAX_BYTES_PER_CS  : integer := 2;
            CS_INACTIVE_CLKS  : integer := 10
            );
        port (
            -- Control/Data Signals,
            i_Rst_L : in std_logic;     -- FPGA Reset
            i_Clk   : in std_logic;     -- FPGA Clock
            
            -- TX (MOSI) Signals
            i_TX_Count : in  std_logic_vector;  -- # bytes per CS low
            i_TX_Byte  : in  std_logic_vector(7 downto 0);  -- Byte to transmit on MOSI
            i_TX_DV    : in  std_logic;     -- Data Valid Pulse with i_TX_Byte
            o_TX_Ready : out std_logic;     -- Transmit Ready for next byte
            
            -- RX (MISO) Signals
            o_RX_Count : out std_logic_vector;  -- Index RX byte
            o_RX_DV    : out std_logic;  -- Data Valid pulse (1 clock cycle)
            o_RX_Byte  : out std_logic_vector(7 downto 0);   -- Byte received on MISO

            -- SPI Interface
            o_SPI_Clk  : out std_logic;
            i_SPI_MISO : in  std_logic;
            o_SPI_MOSI : out std_logic;
            o_SPI_CS_n : out std_logic
        );
    end component SPI_Master_With_Single_CS;

    type state_t is (RESET, WAIT_POWER_CTL_BYTE_1, WAIT_POWER_CTL_BYTE_2, WAIT_FRAME_DONE, WAIT_DATAX_BYTE_1, WAIT_DATAX_BYTE_2, WAIT_DATAX_BYTE_3);

    signal current_state, next_state : state_t;

    signal current_tx_count, next_tx_count : std_logic_vector(1 downto 0);
    signal current_tx_byte, next_tx_byte   : std_logic_vector(7 downto 0);
    signal current_tx_dv, next_tx_dv       : std_logic;

    signal rx_count : std_logic_vector(1 downto 0);
    signal rx_dv : std_logic;
    signal rx_byte : std_logic_vector(7 downto 0);
	 
	signal tx_ready : std_logic;

    signal full_value : std_logic_vector(15 downto 0);
    signal averaged_full_value : signed(15 downto 0);
    signal processed_full_value : signed(15 downto 0);

    type sample_array is array (0 to 7) of signed(15 downto 0);
    signal full_value_samples : sample_array := (others => (others => '0'));

    signal value_finished : std_logic := '0';
begin
    processed_full_value <= -signed(averaged_full_value(14 downto 0) & '0') + 320; -- multiply by two and set 0 to the center of the screen

    process (full_value_samples)
        variable sum : signed(18 downto 0) := (others => '0');
    begin
        sum := (others => '0');

        for i in 0 to 7 loop
            sum := sum + resize(full_value_samples(i), 19); -- add them all together
        end loop;

        averaged_full_value <= sum(18 downto 3); -- divide by 8
    end process;

    process (processed_full_value)
        variable converted_value : signed(15 downto 0);
    begin
        converted_value := processed_full_value(15 downto 2) & "00";
        --converted_value := processed_full_value;
        if converted_value <= 20 then
            paddle_pos <= "0000010100"; -- 20
        elsif converted_value >= 620 then
            paddle_pos <= "1001101100"; -- 620
        else
            paddle_pos <= unsigned(converted_value(9 downto 0));
        end if;
    end process;

    u_spi_master: SPI_Master_With_Single_CS
        generic map (
            SPI_MODE          => 3,
            CLKS_PER_HALF_BIT => 250,
            MAX_BYTES_PER_CS  => 3,
            CS_INACTIVE_CLKS  => 1
        )
        port map (
            -- Control/Data Signals,
            i_Rst_L =>  rst_l,
            i_Clk   =>  clk,
            
            -- TX (MOSI) Signals
            i_TX_Count => current_tx_count,
            i_TX_Byte  => current_tx_byte,
            i_TX_DV    => current_tx_dv,
            o_TX_Ready => tx_ready,
            
            -- RX (MISO) Signals
            o_RX_Count => rx_count,
            o_RX_DV    => rx_dv,
            o_RX_Byte  => rx_byte,

            -- SPI Interface
            o_SPI_Clk  => GSENSOR_SCLK,
            i_SPI_MISO => GSENSOR_SDO,
            o_SPI_MOSI => GSENSOR_SDI,
            o_SPI_CS_n => GSENSOR_CS_N
        );

    process (clk)
    begin
        if rising_edge(clk) then
            if rst_l = '0' then
                full_value <= (others => '0');
                full_value_samples <= (others => (others => '0'));
                value_finished <= '0';
            else 
                if rx_dv = '1' then
                    if current_state = WAIT_DATAX_BYTE_2 then
                        full_value(7 downto 0) <= rx_byte;
                    elsif current_state = WAIT_DATAX_BYTE_3 then
                        full_value(15 downto 8) <= rx_byte;
                        value_finished <= '1';
                    end if;
                end if;

                if value_finished = '1' then
                    value_finished <= '0';
                    full_value_samples(1 to 7) <= full_value_samples(0 to 6);
                    full_value_samples(0) <= signed(full_value);
                end if;
            end if;
        end if;
    end process;

    process (clk) 
    begin
        if rising_edge(clk) then
            if rst_l = '0' then
                current_state    <= RESET;
                current_tx_count <= "00";
                current_tx_byte  <= "00000000";
                current_tx_dv    <= '0';
            else
                current_state    <= next_state;
                current_tx_count <= next_tx_count;
                current_tx_byte  <= next_tx_byte;
                current_tx_dv    <= next_tx_dv;
            end if;
        end if;
    end process;

    process (tx_ready, frame_done, current_state)
    begin
        case current_state is
            when RESET =>
                if frame_done = '1' then
                    next_state    <= WAIT_POWER_CTL_BYTE_1;
                    next_tx_count <= "10";
                    next_tx_byte  <= '0' & '0' & "101101";
                    next_tx_dv    <= '1';
                else 
                    next_state    <= RESET;
                    next_tx_count <= "00";
                    next_tx_byte  <= X"00";
                    next_tx_dv    <= '0';
                end if;
            when WAIT_POWER_CTL_BYTE_1 =>
                if tx_ready = '1' then
                    next_state    <= WAIT_POWER_CTL_BYTE_2;
                    next_tx_count <= "10";
                    next_tx_byte  <= X"08";
                    next_tx_dv    <= '1';
                else
                    next_state    <= WAIT_POWER_CTL_BYTE_1;
                    next_tx_count <= "00";
                    next_tx_byte  <= X"00";
                    next_tx_dv    <= '0';
                end if;
            when WAIT_POWER_CTL_BYTE_2 =>
                if tx_ready = '1' then
                    next_state    <= WAIT_FRAME_DONE;
                    next_tx_count <= "00";
                    next_tx_byte  <= X"00";
                    next_tx_dv    <= '0';
                else
                    next_state    <= WAIT_POWER_CTL_BYTE_2;
                    next_tx_count <= "00";
                    next_tx_byte  <= X"00";
                    next_tx_dv    <= '0';
                end if;
            when WAIT_FRAME_DONE =>
                if frame_done = '1' then
                    next_state    <= WAIT_DATAX_BYTE_1;
                    next_tx_count <= "11";
                    next_tx_byte  <= '1' & '1' & "110010";
                    next_tx_dv    <= '1';
                else
                    next_state    <= WAIT_FRAME_DONE;
                    next_tx_count <= "00";
                    next_tx_byte  <= X"00";
                    next_tx_dv    <= '0';
                end if;
            when WAIT_DATAX_BYTE_1 =>
                if tx_ready = '1' then
                    next_state    <= WAIT_DATAX_BYTE_2;
                    next_tx_count <= "11";
                    next_tx_byte  <= X"00";
                    next_tx_dv    <= '1';
                else
                    next_state    <= WAIT_DATAX_BYTE_1;
                    next_tx_count <= "00";
                    next_tx_byte  <= X"00";
                    next_tx_dv    <= '0';
                end if;
            when WAIT_DATAX_BYTE_2 =>
                if tx_ready = '1' then
                    next_state    <= WAIT_DATAX_BYTE_3;
                    next_tx_count <= "11";
                    next_tx_byte  <= X"00";
                    next_tx_dv    <= '1';
                else
                    next_state    <= WAIT_DATAX_BYTE_2;
                    next_tx_count <= "00";
                    next_tx_byte  <= X"00";
                    next_tx_dv    <= '0';
                end if;
            when WAIT_DATAX_BYTE_3 =>
                if tx_ready = '1' then
                    next_state    <= WAIT_FRAME_DONE;
                    next_tx_count <= "00";
                    next_tx_byte  <= X"00";
                    next_tx_dv    <= '0';
                else
                    next_state    <= WAIT_DATAX_BYTE_3;
                    next_tx_count <= "00";
                    next_tx_byte  <= X"00";
                    next_tx_dv    <= '0';
                end if;
            when others =>
                next_state    <= RESET;
                next_tx_count <= "10";
                next_tx_byte  <= '0' & '0' & "101101";
                next_tx_dv    <= '1';
			end case;
    end process;

end architecture ; -- arch