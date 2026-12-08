library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity i2s_driver is
    port (
        clk    : in  std_logic;
        rst_l  : in  std_logic;
        clk_en : in  std_logic;
        sample : in  std_logic_vector(15 downto 0);
        bck    : out std_logic;
        lck    : out std_logic;
        dout   : out std_logic
    );
end entity i2s_driver;

architecture driver of i2s_driver is
    constant PAD_ZEROS : std_logic_vector(14 downto 0) := (others => '0');

    signal shift_reg : std_logic_vector(63 downto 0) := (others => '0');
    signal bit_count : unsigned(5 downto 0)          := (others => '0');
    signal bck_reg   : std_logic                     := '0';
begin

    bck  <= bck_reg;
    lck  <= bit_count(5);
    dout <= shift_reg(63);

    process(clk)
    begin
        if rising_edge(clk) then
            if rst_l = '0' then
                bck_reg   <= '0';
                bit_count <= (others => '0');
                shift_reg <= (others => '0');
            elsif clk_en = '1' then
                bck_reg <= not bck_reg;

                if bck_reg = '1' then
                    bit_count <= bit_count + 1;

                    if bit_count = 63 then
                        shift_reg <= '0' & sample & PAD_ZEROS & '0' & sample & PAD_ZEROS;
                    else
                        shift_reg <= shift_reg(62 downto 0) & '0';
                    end if;
                end if;
            end if;
        end if;
    end process;

end architecture driver;
