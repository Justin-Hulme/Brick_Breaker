library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_clk_en_gen is
end entity tb_clk_en_gen;

architecture sim of tb_clk_en_gen is

    constant CLK_PERIOD : time := 40 ns;

    signal clk        : std_logic := '0';
    signal rst_l      : std_logic := '0';
    signal i2s_clk_en : std_logic;
    signal apu_clk_en : std_logic;
    signal sim_done   : boolean := false;

begin

    u_dut: entity work.clk_en_gen
        port map (
            clk        => clk,
            rst_l      => rst_l,
            i2s_clk_en => i2s_clk_en,
            apu_clk_en => apu_clk_en
        );

    clk <= not clk after CLK_PERIOD / 2 when not sim_done else '0';

    stim: process
        variable err_cnt      : integer := 0;
        variable i2s_pulses   : integer := 0;
        variable apu_pulses   : integer := 0;
        variable prev_apu_en  : std_logic := '0';
        variable i2s_interval : integer := 0;
    begin
        rst_l <= '0';
        for i in 1 to 5 loop
            wait until rising_edge(clk);
            wait for 1 ns;
            if i2s_clk_en /= '0' or apu_clk_en /= '0' then
                report "FAIL: Enables not zero during reset" severity error;
                err_cnt := err_cnt + 1;
            end if;
        end loop;

        rst_l <= '1';

        for cyc in 1 to 25176 loop
            wait until rising_edge(clk);
            wait for 1 ns;

            i2s_interval := i2s_interval + 1;
            if i2s_clk_en = '1' then
                i2s_pulses := i2s_pulses + 1;
                if i2s_interval /= 4 then
                    report "FAIL: i2s_clk_en interval was " & integer'image(i2s_interval) & " (expected 4)" severity error;
                    err_cnt := err_cnt + 1;
                end if;
                i2s_interval := 0;
            end if;

            if apu_clk_en = '1' then
                apu_pulses := apu_pulses + 1;
                if prev_apu_en = '1' then
                    report "FAIL: apu_clk_en stayed high for two consecutive cycles" severity error;
                    err_cnt := err_cnt + 1;
                end if;
            end if;
            prev_apu_en := apu_clk_en;
        end loop;

        if i2s_pulses /= 6294 then
            report "FAIL: Expected 6294 i2s_clk_en pulses, got " & integer'image(i2s_pulses) severity error;
            err_cnt := err_cnt + 1;
        end if;

        if apu_pulses /= 1789 then
            report "FAIL: Expected 1789 apu_clk_en pulses, got " & integer'image(apu_pulses) severity error;
            err_cnt := err_cnt + 1;
        end if;

        if err_cnt = 0 then
            report "PASS: tb_clk_en_gen completed with 0 errors." severity note;
        else
            report "FAIL: tb_clk_en_gen failed with " & integer'image(err_cnt) & " errors." severity failure;
        end if;

        sim_done <= true;
        wait;
    end process stim;

end architecture sim;
