library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_loader is
end entity tb_loader;

architecture sim of tb_loader is

    constant CLK_PERIOD : time := 40 ns;

    signal clk      : std_logic := '0';
    signal rst_l    : std_logic := '0';
    signal addr_out : unsigned(4 downto 0);
    signal data_out : std_logic_vector(7 downto 0);
    signal wr_en    : std_logic;
    signal sim_done : boolean := false;

    type cmd_rec_t is record
        addr : natural;
        data : std_logic_vector(7 downto 0);
    end record;
    type cmd_array_t is array (0 to 3) of cmd_rec_t;

    -- First 4 writes in Another_Winter_4chan.mif (0000: 150F, 0001: 0880, 0002: 0F00, 0003: 0030)
    constant EXP_FIRST_4 : cmd_array_t := (
        (16#15#, X"0F"),
        (16#08#, X"80"),
        (16#0F#, X"00"),
        (16#00#, X"30")
    );

begin

    u_dut: entity work.loader
        port map (
            clk      => clk,
            rst_l    => rst_l,
            addr_out => addr_out,
            data_out => data_out,
            wr_en    => wr_en
        );

    clk <= not clk after CLK_PERIOD / 2 when not sim_done else '0';

    stim: process
        variable err_cnt    : integer := 0;
        variable wr_seen    : integer := 0;
        variable wait_clks  : integer := 0;
    begin
        rst_l <= '0';
        for i in 1 to 4 loop
            wait until rising_edge(clk);
        end loop;
        rst_l <= '1';

        -- Capture the first 17 writes (indices 0x0000 to 0x0010 in MIF) before the first WAIT command (0x0011: 8001)
        while wr_seen < 17 loop
            wait until rising_edge(clk);
            if wr_en = '1' then
                if wr_seen < 4 then
                    if to_integer(addr_out) /= EXP_FIRST_4(wr_seen).addr or data_out /= EXP_FIRST_4(wr_seen).data then
                        report "FAIL: Write #" & integer'image(wr_seen) & " mismatch (got addr=" & integer'image(to_integer(addr_out)) & ")" severity error;
                        err_cnt := err_cnt + 1;
                    end if;
                end if;
                wr_seen := wr_seen + 1;
            end if;
        end loop;

        -- Next command in MIF is 0x0011: 8001 (WAIT 1 frame = ~419,583 cycles), followed by 0x0012: 0A1D
        wait_clks := 0;
        loop
            wait until rising_edge(clk);
            wait_clks := wait_clks + 1;
            if wr_en = '1' then
                if to_integer(addr_out) /= 16#0A# or data_out /= X"1D" then
                    report "FAIL: Post-delay write mismatch (expected 0x0A / 0x1D)" severity error;
                    err_cnt := err_cnt + 1;
                end if;
                exit;
            end if;
            if wait_clks > 430000 then
                report "FAIL: Timed out waiting for DELAY state to complete" severity error;
                err_cnt := err_cnt + 1;
                exit;
            end if;
        end loop;

        if wait_clks < 419580 or wait_clks > 419600 then
            report "FAIL: Expected ~419583 delay cycles, got " & integer'image(wait_clks) severity error;
            err_cnt := err_cnt + 1;
        end if;

        if err_cnt = 0 then
            report "PASS: tb_loader completed with 0 errors (1-frame delay = " & integer'image(wait_clks) & " cycles)." severity note;
        else
            report "FAIL: tb_loader failed with " & integer'image(err_cnt) & " errors." severity failure;
        end if;

        sim_done <= true;
        wait;
    end process stim;

end architecture sim;
