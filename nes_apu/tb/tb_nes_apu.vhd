library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_nes_apu is
end entity tb_nes_apu;

architecture sim of tb_nes_apu is

    constant CLK_PERIOD : time := 40 ns;

    signal clk            : std_logic := '0';
    signal rst_l          : std_logic := '0';
    signal nes_cpu_clk_en : std_logic := '0';
    signal addr_in        : unsigned(4 downto 0) := (others => '0');
    signal data_in        : std_logic_vector(7 downto 0) := (others => '0');
    signal wr_en          : std_logic := '0';
    signal sample_out     : signed(15 downto 0);
    signal sim_done       : boolean := false;

begin

    u_dut: entity work.nes_apu
        port map (
            clk            => clk,
            rst_l          => rst_l,
            nes_cpu_clk_en => nes_cpu_clk_en,
            addr_in        => addr_in,
            data_in        => data_in,
            wr_en          => wr_en,
            pulse1_sw      => '1',
            pulse2_sw      => '1',
            triangle_sw    => '1',
            noise_sw       => '1',
            music_vol      => "111",
            sample_out     => sample_out
        );

    clk <= not clk after CLK_PERIOD / 2 when not sim_done else '0';

    stim: process
        variable err_cnt : integer := 0;
        variable min_val : integer := 32767;
        variable max_val : integer := -32768;

        procedure write_apu(reg : natural; val : std_logic_vector(7 downto 0)) is
        begin
            addr_in <= to_unsigned(reg, 5);
            data_in <= val;
            wr_en   <= '1';
            wait until rising_edge(clk);
            wait for 1 ns;
            wr_en   <= '0';
        end procedure write_apu;

    begin
        rst_l <= '0';
        for i in 1 to 5 loop
            wait until rising_edge(clk);
        end loop;
        rst_l <= '1';
        wait until rising_edge(clk);

        -- Enable Pulse 1, Pulse 2, Triangle, and Noise ($4015 = 0x0F)
        write_apu(16#15#, X"0F");

        -- Pulse 1: 50% duty, constant volume 15, period = 250 (~440 Hz scale)
        write_apu(16#00#, X"BF");
        write_apu(16#01#, X"08");
        write_apu(16#02#, X"FA");
        write_apu(16#03#, X"08");

        -- Pulse 2: 25% duty, constant volume 12, period = 180
        write_apu(16#04#, X"7C");
        write_apu(16#05#, X"08");
        write_apu(16#06#, X"B4");
        write_apu(16#07#, X"08");

        -- Triangle: control_flag=1, linear=15, period=120
        write_apu(16#08#, X"8F");
        write_apu(16#0A#, X"78");
        write_apu(16#0B#, X"08");

        -- Noise: length_halt=1, constant_volume=1, volume=10, period_idx=4 (64 APU cycles)
        write_apu(16#0C#, X"3A");
        write_apu(16#0E#, X"04");
        write_apu(16#0F#, X"08");

        -- Run ~150,000 clocks (~6 ms) with 1/14 CPU clock enable (all 4 channels)
        for cyc in 0 to 150000 loop
            if (cyc mod 14) = 0 then
                nes_cpu_clk_en <= '1';
            else
                nes_cpu_clk_en <= '0';
            end if;
            wait until rising_edge(clk);

            if (cyc mod 512) = 10 then
                if to_integer(sample_out) < min_val then min_val := to_integer(sample_out); end if;
                if to_integer(sample_out) > max_val then max_val := to_integer(sample_out); end if;
            end if;
        end loop;

        if max_val < 1000 or min_val > -1000 then
            report "FAIL: nes_apu output did not oscillate as expected (min=" & integer'image(min_val) & ", max=" & integer'image(max_val) & ")" severity error;
            err_cnt := err_cnt + 1;
        end if;

        -- Mute others and verify Triangle alone oscillates ($4015 = 0x04)
        write_apu(16#15#, X"04");
        min_val := 32767;
        max_val := -32768;
        for cyc in 0 to 350000 loop
            if (cyc mod 14) = 0 then
                nes_cpu_clk_en <= '1';
            else
                nes_cpu_clk_en <= '0';
            end if;
            wait until rising_edge(clk);

            if cyc > 150000 and (cyc mod 512) = 10 then
                if to_integer(sample_out) < min_val then min_val := to_integer(sample_out); end if;
                if to_integer(sample_out) > max_val then max_val := to_integer(sample_out); end if;
            end if;
        end loop;

        if max_val < 1000 or min_val > -1000 then
            report "FAIL: Triangle-only output did not oscillate via nes_apu (min=" & integer'image(min_val) & ", max=" & integer'image(max_val) & ")" severity error;
            err_cnt := err_cnt + 1;
        end if;

        -- Mute others and verify Noise alone oscillates ($4015 = 0x08)
        write_apu(16#15#, X"08");
        write_apu(16#0F#, X"08"); -- Reload noise length counter
        min_val := 32767;
        max_val := -32768;
        for cyc in 0 to 350000 loop
            if (cyc mod 14) = 0 then
                nes_cpu_clk_en <= '1';
            else
                nes_cpu_clk_en <= '0';
            end if;
            wait until rising_edge(clk);

            if cyc > 150000 and (cyc mod 512) = 10 then
                if to_integer(sample_out) < min_val then min_val := to_integer(sample_out); end if;
                if to_integer(sample_out) > max_val then max_val := to_integer(sample_out); end if;
            end if;
        end loop;

        if max_val < 500 or min_val > -500 then
            report "FAIL: Noise-only output did not oscillate via nes_apu (min=" & integer'image(min_val) & ", max=" & integer'image(max_val) & ")" severity error;
            err_cnt := err_cnt + 1;
        end if;

        if err_cnt = 0 then
            report "PASS: tb_nes_apu completed with 0 errors (min=" & integer'image(min_val) & ", max=" & integer'image(max_val) & ")." severity note;
        else
            report "FAIL: tb_nes_apu failed with " & integer'image(err_cnt) & " errors." severity failure;
        end if;

        sim_done <= true;
        wait;
    end process stim;

end architecture sim;
