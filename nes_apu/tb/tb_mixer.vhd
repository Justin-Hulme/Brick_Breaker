library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_mixer is
end entity tb_mixer;

architecture sim of tb_mixer is

    constant CLK_PERIOD : time := 40 ns;

    signal clk         : std_logic := '0';
    signal pulse1_in   : unsigned(3 downto 0) := (others => '0');
    signal pulse2_in   : unsigned(3 downto 0) := (others => '0');
    signal triangle_in : unsigned(3 downto 0) := (others => '0');
    signal noise_in    : unsigned(3 downto 0) := (others => '0');
    signal sample_out  : signed(15 downto 0);
    signal sim_done    : boolean := false;

begin

    u_dut: entity work.mixer
        port map (
            clk         => clk,
            pulse1_in   => pulse1_in,
            pulse2_in   => pulse2_in,
            triangle_in => triangle_in,
            noise_in    => noise_in,
            sample_out  => sample_out
        );

    clk <= not clk after CLK_PERIOD / 2 when not sim_done else '0';

    stim: process
        variable err_cnt : integer := 0;
        variable min_val : integer := 32767;
        variable max_val : integer := -32768;

        procedure step_sample(n : natural) is
        begin
            for i in 1 to n * 512 loop
                wait until rising_edge(clk);
            end loop;
            wait for 1 ns;
        end procedure step_sample;

    begin
        -- 1. Silence test
        step_sample(4);
        if to_integer(sample_out) /= 0 then
            report "FAIL: Silence output non-zero (" & integer'image(to_integer(sample_out)) & ")" severity error;
            err_cnt := err_cnt + 1;
        end if;

        -- 2. Pulse ROM step + HPF DC blocker decay test
        pulse1_in <= to_unsigned(15, 4);
        step_sample(1);
        if to_integer(sample_out) < 4500 or to_integer(sample_out) > 5000 then
            report "FAIL: Pulse=15 initial step out of expected range (~4885), got " & integer'image(to_integer(sample_out)) severity error;
            err_cnt := err_cnt + 1;
        end if;

        -- Hold DC level for 2500 samples; HPF should drain offset close to 0
        step_sample(2500);
        if abs(to_integer(sample_out)) > 100 then
            report "FAIL: HPF did not block DC offset, sample_out = " & integer'image(to_integer(sample_out)) severity error;
            err_cnt := err_cnt + 1;
        end if;

        -- 3. Triangle + Noise ROM non-zero check
        pulse1_in <= (others => '0');
        step_sample(2500); -- settle back to 0

        triangle_in <= to_unsigned(15, 4);
        noise_in    <= to_unsigned(15, 4);
        step_sample(1);
        if to_integer(sample_out) < 11000 then
            report "FAIL: Triangle+Noise max step too low (~12200), got " & integer'image(to_integer(sample_out)) severity error;
            err_cnt := err_cnt + 1;
        end if;

        -- 4. AC square wave should swing symmetrically positive and negative
        triangle_in <= (others => '0');
        noise_in    <= (others => '0');
        step_sample(2500);

        -- Run 160 square-wave cycles (3200 samples, >6*tau) so HPF centers at 0 (+/-2447), checking steady state
        for cyc in 1 to 160 loop
            pulse1_in <= to_unsigned(15, 4);
            for s in 1 to 10 loop
                step_sample(1);
                if cyc > 140 then
                    if to_integer(sample_out) > max_val then max_val := to_integer(sample_out); end if;
                    if to_integer(sample_out) < min_val then min_val := to_integer(sample_out); end if;
                end if;
            end loop;

            pulse1_in <= to_unsigned(0, 4);
            for s in 1 to 10 loop
                step_sample(1);
                if cyc > 140 then
                    if to_integer(sample_out) > max_val then max_val := to_integer(sample_out); end if;
                    if to_integer(sample_out) < min_val then min_val := to_integer(sample_out); end if;
                end if;
            end loop;
        end loop;

        if max_val < 2000 or min_val > -2000 then
            report "FAIL: AC waveform did not swing cleanly (min=" & integer'image(min_val) & ", max=" & integer'image(max_val) & ")" severity error;
            err_cnt := err_cnt + 1;
        end if;

        if err_cnt = 0 then
            report "PASS: tb_mixer completed with 0 errors (min=" & integer'image(min_val) & ", max=" & integer'image(max_val) & ")." severity note;
        else
            report "FAIL: tb_mixer failed with " & integer'image(err_cnt) & " errors." severity failure;
        end if;

        sim_done <= true;
        wait;
    end process stim;

end architecture sim;
