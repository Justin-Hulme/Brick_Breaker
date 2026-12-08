library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_i2s_driver is
end entity tb_i2s_driver;

architecture sim of tb_i2s_driver is

    constant CLK_PERIOD : time := 40 ns;

    signal clk      : std_logic := '0';
    signal rst_l    : std_logic := '0';
    signal clk_en   : std_logic := '0';
    signal sample   : std_logic_vector(15 downto 0) := (others => '0');
    signal bck      : std_logic;
    signal lck      : std_logic;
    signal dout     : std_logic;
    signal sim_done : boolean := false;

    type sample_array_t is array (0 to 3) of std_logic_vector(15 downto 0);
    constant TEST_SAMPLES : sample_array_t := (
        X"5A3C",
        X"8001",
        X"7FFF",
        X"CAFE"
    );

begin

    u_dut: entity work.i2s_driver
        port map (
            clk    => clk,
            rst_l  => rst_l,
            clk_en => clk_en,
            sample => sample,
            bck    => bck,
            lck    => lck,
            dout   => dout
        );

    clk <= not clk after CLK_PERIOD / 2 when not sim_done else '0';

    clk_en_proc: process
    begin
        while not sim_done loop
            for i in 0 to 3 loop
                wait until rising_edge(clk);
                if i = 3 then
                    clk_en <= '1';
                else
                    clk_en <= '0';
                end if;
            end loop;
        end loop;
        wait;
    end process clk_en_proc;

    verify_proc: process
        variable err_cnt    : integer := 0;
        variable left_word  : std_logic_vector(15 downto 0);
        variable right_word : std_logic_vector(15 downto 0);
    begin
        rst_l  <= '0';
        sample <= TEST_SAMPLES(0);
        for i in 1 to 10 loop
            wait until rising_edge(clk);
        end loop;
        rst_l <= '1';

        -- Wait for first full frame wrap so shift_reg loads TEST_SAMPLES(0)
        wait until rising_edge(lck);
        wait until falling_edge(lck);

        for idx in 0 to 3 loop
            -- 1st BCK rising edge after LCK falls: Philips I2S 1-BCK dummy bit ('0')
            wait until rising_edge(bck);
            if lck /= '0' or dout /= '0' then
                report "FAIL: Left dummy bit mismatch at frame " & integer'image(idx) severity error;
                err_cnt := err_cnt + 1;
            end if;

            -- i2s_driver already latched TEST_SAMPLES(idx) at bit_count=63->0; load next sample for the upcoming frame
            if idx < 3 then
                sample <= TEST_SAMPLES(idx + 1);
            end if;

            -- Next 16 BCK rising edges: Left 16-bit sample MSB..LSB
            for b in 15 downto 0 loop
                wait until rising_edge(bck);
                if lck /= '0' then
                    report "FAIL: lck went high early during Left channel" severity error;
                    err_cnt := err_cnt + 1;
                end if;
                left_word(b) := dout;
            end loop;

            -- Next 15 BCK rising edges: Left zero padding
            for b in 1 to 15 loop
                wait until rising_edge(bck);
                if lck /= '0' or dout /= '0' then
                    report "FAIL: Left padding bit not zero" severity error;
                    err_cnt := err_cnt + 1;
                end if;
            end loop;

            -- 1st BCK rising edge after LCK rises: Right dummy bit ('0')
            wait until rising_edge(bck);
            if lck /= '1' or dout /= '0' then
                report "FAIL: Right dummy bit mismatch at frame " & integer'image(idx) severity error;
                err_cnt := err_cnt + 1;
            end if;

            -- Next 16 BCK rising edges: Right 16-bit sample MSB..LSB
            for b in 15 downto 0 loop
                wait until rising_edge(bck);
                if lck /= '1' then
                    report "FAIL: lck went low early during Right channel" severity error;
                    err_cnt := err_cnt + 1;
                end if;
                right_word(b) := dout;
            end loop;

            -- Next 15 BCK rising edges: Right zero padding
            for b in 1 to 15 loop
                wait until rising_edge(bck);
                if lck /= '1' or dout /= '0' then
                    report "FAIL: Right padding bit not zero" severity error;
                    err_cnt := err_cnt + 1;
                end if;
            end loop;

            if left_word /= TEST_SAMPLES(idx) then
                report "FAIL: Frame " & integer'image(idx) & " Left word mismatch" severity error;
                err_cnt := err_cnt + 1;
            end if;

            if right_word /= TEST_SAMPLES(idx) then
                report "FAIL: Frame " & integer'image(idx) & " Right word mismatch" severity error;
                err_cnt := err_cnt + 1;
            end if;
        end loop;

        if err_cnt = 0 then
            report "PASS: tb_i2s_driver completed with 0 errors (64xfs Philips I2S verified)." severity note;
        else
            report "FAIL: tb_i2s_driver failed with " & integer'image(err_cnt) & " errors." severity failure;
        end if;

        sim_done <= true;
        wait;
    end process verify_proc;

end architecture sim;
