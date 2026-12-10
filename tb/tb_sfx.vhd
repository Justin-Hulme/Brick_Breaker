library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_sfx is
end entity tb_sfx;

architecture sim of tb_sfx is

    constant CLK_PERIOD : time := 40 ns;

    -- Expected half-periods in clk_25 cycles (count_to + 1)
    constant EXP_HALF_C4 : integer := (96088 / 2) + 1;  -- 48045
    constant EXP_HALF_G4 : integer := (64222 / 2) + 1;  -- 32112
    constant EXP_HALF_E4 : integer := (76288 / 2) + 1;  -- 38145
    constant EXP_HALF_E3 : integer := (152576 / 2) + 1; -- 76289

    constant FIRST_LEN   : integer := 8307739 / 4;
    constant SECOND_LEN  : integer := 16615478 / 4;

    signal clk_25          : std_logic := '0';
    signal rst_l           : std_logic := '0';
    signal sound_selection : unsigned(1 downto 0) := (others => '0');
    signal sound_trigger   : std_logic := '0';
    signal sfx_out         : signed(15 downto 0);
    signal sim_done        : boolean := false;

begin

    u_dut: entity work.sfx
        port map (
            clk_25          => clk_25,
            rst_l           => rst_l,
            sound_selection => sound_selection,
            sound_trigger   => sound_trigger,
            sfx_out         => sfx_out
        );

    clk_25 <= not clk_25 after CLK_PERIOD / 2 when not sim_done else '0';

    stim: process
        variable err_cnt     : integer := 0;
        variable prev_sample : signed(15 downto 0);
        variable cyc         : integer;

        procedure trigger_sound(sel : unsigned(1 downto 0)) is
        begin
            sound_selection <= sel;
            sound_trigger   <= '1';
            wait until rising_edge(clk_25);
            wait for 1 ns;
            sound_trigger   <= '0';
            -- Allow 3 cycles for FSM -> counter clear -> sfx_out zeroing pipeline
            for k in 1 to 3 loop
                wait until rising_edge(clk_25);
            end loop;
            wait for 1 ns;
        end procedure trigger_sound;

        -- Wait for first non-zero sample, then measure one full half-period between transitions
        procedure measure_half_period(
            exp_clks  : integer;
            tolerance : integer;
            msg       : string
        ) is
            variable first_wait : integer := 0;
            variable half_clks  : integer := 0;
        begin
            -- Wait until waveform is actively toggling
            while sfx_out = 0 loop
                wait until rising_edge(clk_25);
                wait for 1 ns;
                first_wait := first_wait + 1;
                if first_wait > exp_clks + 50 then
                    report "FAIL [" & msg & "]: sfx_out stayed 0" severity error;
                    err_cnt := err_cnt + 1;
                    return;
                end if;
            end loop;

            -- Sync to next edge transition
            prev_sample := sfx_out;
            first_wait  := 0;
            while sfx_out = prev_sample loop
                wait until rising_edge(clk_25);
                wait for 1 ns;
                first_wait := first_wait + 1;
                if first_wait > exp_clks + 50 then
                    report "FAIL [" & msg & "]: sfx_out did not toggle" severity error;
                    err_cnt := err_cnt + 1;
                    return;
                end if;
            end loop;

            if abs(to_integer(sfx_out)) /= 16000 then
                report "FAIL [" & msg & "]: expected +/-16000 amplitude, got " &
                       integer'image(to_integer(sfx_out)) severity error;
                err_cnt := err_cnt + 1;
            end if;

            -- Count clocks until the following transition
            prev_sample := sfx_out;
            half_clks   := 0;
            while sfx_out = prev_sample loop
                wait until rising_edge(clk_25);
                wait for 1 ns;
                half_clks := half_clks + 1;
                if half_clks > exp_clks + 50 then
                    report "FAIL [" & msg & "]: timed out measuring half-period" severity error;
                    err_cnt := err_cnt + 1;
                    return;
                end if;
            end loop;

            if abs(half_clks - exp_clks) > tolerance then
                report "FAIL [" & msg & "]: expected half-period " & integer'image(exp_clks) &
                       ", got " & integer'image(half_clks) severity error;
                err_cnt := err_cnt + 1;
            end if;
        end procedure measure_half_period;

    begin
        -- 1. Reset check
        rst_l <= '0';
        for i in 1 to 4 loop
            wait until rising_edge(clk_25);
        end loop;
        wait for 1 ns;
        if sfx_out /= 0 then
            report "FAIL [Reset]: expected sfx_out=0" severity error;
            err_cnt := err_cnt + 1;
        end if;
        rst_l <= '1';
        wait until rising_edge(clk_25);
        wait for 1 ns;

        -- 2. Trigger selection "00" (C4 -> G4 -> IDLE)
        trigger_sound("00");
        measure_half_period(EXP_HALF_C4, 2, "Selection 00 FIRST_NOTE (C4)");

        -- Advance past FIRST_NOTE into SECOND_NOTE
        for i in 1 to FIRST_LEN + 20 loop
            wait until rising_edge(clk_25);
        end loop;
        wait for 1 ns;
        measure_half_period(EXP_HALF_G4, 2, "Selection 00 SECOND_NOTE (G4)");

        -- Advance past SECOND_NOTE into IDLE and verify silence
        cyc := 0;
        while cyc < SECOND_LEN + 200 loop
            wait until rising_edge(clk_25);
            cyc := cyc + 1;
        end loop;
        wait for 1 ns;
        if sfx_out /= 0 then
            report "FAIL [Return to IDLE]: expected sfx_out=0 after SECOND_NOTE" severity error;
            err_cnt := err_cnt + 1;
        end if;

        -- 3. Trigger "11" (E3) and re-trigger mid-note with "01" (E4)
        trigger_sound("11");
        measure_half_period(EXP_HALF_E3, 2, "Selection 11 FIRST_NOTE (E3)");

        trigger_sound("01");
        measure_half_period(EXP_HALF_E4, 2, "Mid-note retrigger to Selection 01 (E4)");

        -- 4. Verify reset silences active note
        rst_l <= '0';
        for i in 1 to 4 loop
            wait until rising_edge(clk_25);
        end loop;
        wait for 1 ns;
        if sfx_out /= 0 then
            report "FAIL [Mid-note reset]: expected sfx_out=0" severity error;
            err_cnt := err_cnt + 1;
        end if;

        if err_cnt = 0 then
            report "PASS: tb_sfx completed with 0 errors." severity note;
        else
            report "FAIL: tb_sfx failed with " & integer'image(err_cnt) & " errors." severity failure;
        end if;

        sim_done <= true;
        wait;
    end process stim;

end architecture sim;
