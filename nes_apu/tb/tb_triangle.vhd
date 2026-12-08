library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_triangle is
end entity tb_triangle;

architecture sim of tb_triangle is

    constant CLK_PERIOD : time := 40 ns;

    signal clk            : std_logic := '0';
    signal rst_l          : std_logic := '0';
    signal cpu_clk_en     : std_logic := '0';
    signal q_frame_strobe : std_logic := '0';
    signal h_frame_strobe : std_logic := '0';
    signal addr_in        : unsigned(4 downto 0) := (others => '0');
    signal data_in        : std_logic_vector(7 downto 0) := (others => '0');
    signal wr_en          : std_logic := '0';
    signal chan_enable    : std_logic := '0';
    signal sample_out     : unsigned(3 downto 0);
    signal sim_done       : boolean := false;

begin

    u_dut: entity work.triangle
        port map (
            clk            => clk,
            rst_l          => rst_l,
            cpu_clk_en     => cpu_clk_en,
            q_frame_strobe => q_frame_strobe,
            h_frame_strobe => h_frame_strobe,
            addr_in        => addr_in,
            data_in        => data_in,
            wr_en          => wr_en,
            chan_enable    => chan_enable,
            sample_out     => sample_out
        );

    clk <= not clk after CLK_PERIOD / 2 when not sim_done else '0';

    stim: process
        variable err_cnt : integer := 0;

        procedure write_reg(reg : natural; val : std_logic_vector(7 downto 0)) is
        begin
            addr_in <= to_unsigned(reg, 5);
            data_in <= val;
            wr_en   <= '1';
            wait until rising_edge(clk);
            wait for 1 ns;
            wr_en   <= '0';
        end procedure write_reg;

        procedure tick_cpu(count : natural) is
        begin
            for i in 1 to count loop
                cpu_clk_en <= '1';
                wait until rising_edge(clk);
                wait for 1 ns;
                cpu_clk_en <= '0';
            end loop;
        end procedure tick_cpu;

        procedure pulse_q is
        begin
            q_frame_strobe <= '1';
            wait until rising_edge(clk);
            wait for 1 ns;
            q_frame_strobe <= '0';
        end procedure pulse_q;

        procedure pulse_h is
        begin
            h_frame_strobe <= '1';
            wait until rising_edge(clk);
            wait for 1 ns;
            h_frame_strobe <= '0';
        end procedure pulse_h;

        procedure assert_sample(exp : natural; msg : string) is
        begin
            if to_integer(sample_out) /= exp then
                report "FAIL [" & msg & "]: expected " & integer'image(exp) & ", got " & integer'image(to_integer(sample_out)) severity error;
                err_cnt := err_cnt + 1;
            end if;
        end procedure assert_sample;

        type tri_wave_t is array (0 to 31) of natural;
        constant EXPECTED_TRI : tri_wave_t := (
            15, 14, 13, 12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1, 0,
            0,  1,  2,  3,  4,  5,  6, 7, 8, 9, 10, 11, 12, 13, 14, 15
        );

    begin
        rst_l       <= '0';
        chan_enable <= '0';
        wait until rising_edge(clk);
        wait for 1 ns;
        assert_sample(0, "Reset");
        rst_l <= '1';

        -- 1. Enable channel and verify 32-step triangle sequence (period = 4 => 5 CPU ticks/step)
        chan_enable <= '1';
        write_reg(8,  X"83"); -- control_flag=1 (halt length & keep reload), linear_reload_val=3
        write_reg(10, X"04"); -- timer_period = 4 (>= 2)
        write_reg(11, X"08"); -- length index 1 = 254, linear_reload_flag = 1
        pulse_q;              -- Load linear_counter = 3

        -- Sequencer resets to step 15 (= 0); timer_count=0 so 1st tick reloads 4 and advances to step 16
        assert_sample(EXPECTED_TRI(15), "Triangle initial step 15 (= 0)");
        tick_cpu(1);
        for s in 16 to 46 loop
            assert_sample(EXPECTED_TRI(s mod 32), "Triangle step " & integer'image(s mod 32));
            tick_cpu(5);
        end loop;
        assert_sample(EXPECTED_TRI(15), "Triangle step wrap back to 15");

        -- Advance to step 20 (sample_out = 4) before freezing with period < 2
        tick_cpu(5 * 5);
        assert_sample(4, "Advance to step 20 before freeze test");

        -- 2. Verify ultrasonic mute when timer_period < 2
        write_reg(10, X"01"); -- period = 1 < 2
        wait for 1 ns;
        assert_sample(0, "Ultrasonic mute when period < 2");

        -- Restore period = 4 and confirm sequencer stayed frozen at step 20 (= 4)
        tick_cpu(20);
        write_reg(10, X"04");
        wait for 1 ns;
        assert_sample(4, "Sequencer remained frozen while period < 2");

        -- 3. Verify linear counter countdown when control_flag = 0
        write_reg(8,  X"02"); -- control_flag=0, linear_reload_val=2
        write_reg(11, X"08"); -- linear_reload_flag=1
        pulse_q;              -- linear_counter <= 2, linear_reload_flag <= 0
        while to_integer(sample_out) = 0 loop
            tick_cpu(1);
        end loop;
        if to_integer(sample_out) = 0 then
            report "FAIL [Linear counter=2]: expected non-zero sample" severity error;
            err_cnt := err_cnt + 1;
        end if;
        pulse_q; -- linear_counter <= 1
        if to_integer(sample_out) = 0 then
            report "FAIL [Linear counter=1]: expected non-zero sample" severity error;
            err_cnt := err_cnt + 1;
        end if;
        pulse_q; -- linear_counter <= 0
        assert_sample(0, "Linear counter=0 mutes output");

        -- 4. Verify length counter countdown (h_frame_strobe) & $4015 disable mute
        write_reg(8,  X"0F"); -- control_flag=0, linear_reload_val=15
        write_reg(11, X"18"); -- index 3 => LENGTH_TABLE(3) = 2
        pulse_q;
        while to_integer(sample_out) = 0 loop
            tick_cpu(1);
        end loop;
        if to_integer(sample_out) = 0 then
            report "FAIL [Length=2]: expected non-zero sample" severity error;
            err_cnt := err_cnt + 1;
        end if;
        pulse_h; -- length_count = 1
        if to_integer(sample_out) = 0 then
            report "FAIL [Length=1]: expected non-zero sample" severity error;
            err_cnt := err_cnt + 1;
        end if;
        pulse_h; -- length_count = 0
        assert_sample(0, "Length=0 mutes output");

        -- Verify chan_enable = '0' clears length_count permanently
        write_reg(11, X"08"); -- length = 254
        pulse_q;
        while to_integer(sample_out) = 0 loop
            tick_cpu(1);
        end loop;
        chan_enable <= '0';
        wait until rising_edge(clk);
        wait for 1 ns;
        chan_enable <= '1';
        wait until rising_edge(clk);
        wait for 1 ns;
        assert_sample(0, "Cleared length_count after chan_enable=0");

        if err_cnt = 0 then
            report "PASS: tb_triangle completed with 0 errors." severity note;
        else
            report "FAIL: tb_triangle failed with " & integer'image(err_cnt) & " errors." severity failure;
        end if;

        sim_done <= true;
        wait;
    end process stim;

end architecture sim;
