library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_frame_counter is
end entity tb_frame_counter;

architecture sim of tb_frame_counter is

    constant CLK_PERIOD : time := 40 ns;

    signal clk            : std_logic := '0';
    signal rst_l          : std_logic := '0';
    signal clk_en         : std_logic := '0';
    signal addr_in        : unsigned(4 downto 0) := (others => '0');
    signal data_in        : std_logic_vector(7 downto 0) := (others => '0');
    signal wr_en          : std_logic := '0';
    signal q_frame_strobe : std_logic;
    signal h_frame_strobe : std_logic;
    signal sim_done       : boolean := false;

begin

    u_dut: entity work.frame_counter
        port map (
            clk            => clk,
            rst_l          => rst_l,
            clk_en         => clk_en,
            addr_in        => addr_in,
            data_in        => data_in,
            wr_en          => wr_en,
            q_frame_strobe => q_frame_strobe,
            h_frame_strobe => h_frame_strobe
        );

    clk <= not clk after CLK_PERIOD / 2 when not sim_done else '0';

    stim: process
        variable err_cnt : integer := 0;

        procedure step_apu is
        begin
            clk_en <= '1';
            wait until rising_edge(clk);
            wait for 1 ns;
            clk_en <= '0';
        end procedure step_apu;

        procedure check_strobes(cyc : integer; exp_q : std_logic; exp_h : std_logic; label_str : string) is
        begin
            if q_frame_strobe /= exp_q then
                report "FAIL [" & label_str & "] cycle " & integer'image(cyc) & ": q_frame_strobe mismatch" severity error;
                err_cnt := err_cnt + 1;
            end if;
            if h_frame_strobe /= exp_h then
                report "FAIL [" & label_str & "] cycle " & integer'image(cyc) & ": h_frame_strobe mismatch" severity error;
                err_cnt := err_cnt + 1;
            end if;
        end procedure check_strobes;

    begin
        rst_l <= '0';
        wait until rising_edge(clk);
        wait for 1 ns;
        check_strobes(0, '0', '0', "Reset");
        rst_l <= '1';

        -- 1. Test Mode 0 (4-step sequence) + wrap-around check
        for cyc in 0 to 14914 loop
            step_apu;
            if cyc = 3728 or cyc = 11185 then
                check_strobes(cyc, '1', '0', "Mode 0");
            elsif cyc = 7456 or cyc = 14914 then
                check_strobes(cyc, '1', '1', "Mode 0");
            else
                check_strobes(cyc, '0', '0', "Mode 0");
            end if;
        end loop;

        -- Verify wrap-around restarts cleanly at Step 1 (3728)
        for cyc in 0 to 3728 loop
            step_apu;
            if cyc = 3728 then
                check_strobes(cyc, '1', '0', "Mode 0 wrap");
            else
                check_strobes(cyc, '0', '0', "Mode 0 wrap");
            end if;
        end loop;

        -- 2. Test Mode 1 (5-step sequence) via $4017 write
        addr_in <= "10111";
        data_in <= X"80";
        wr_en   <= '1';
        wait until rising_edge(clk);
        wait for 1 ns;
        wr_en   <= '0';
        check_strobes(0, '1', '1', "Mode 1 immediate write");

        for cyc in 0 to 18640 loop
            step_apu;
            if cyc = 3728 or cyc = 11185 then
                check_strobes(cyc, '1', '0', "Mode 1");
            elsif cyc = 7456 or cyc = 18640 then
                check_strobes(cyc, '1', '1', "Mode 1");
            else
                check_strobes(cyc, '0', '0', "Mode 1");
            end if;
        end loop;

        if err_cnt = 0 then
            report "PASS: tb_frame_counter completed with 0 errors." severity note;
        else
            report "FAIL: tb_frame_counter failed with " & integer'image(err_cnt) & " errors." severity failure;
        end if;

        sim_done <= true;
        wait;
    end process stim;

end architecture sim;
