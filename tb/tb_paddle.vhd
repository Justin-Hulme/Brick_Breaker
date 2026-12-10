library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_paddle is
end entity tb_paddle;

architecture sim of tb_paddle is

    constant CLK_PERIOD : time := 40 ns;

    signal clk               : std_logic := '0';
    signal active_region     : std_logic := '1';
    signal center_x_pos      : unsigned(9 downto 0) := to_unsigned(320, 10);
    signal x_in              : unsigned(10 downto 0) := (others => '0');
    signal y_in              : unsigned(10 downto 0) := (others => '0');
    signal ball_pos_x        : unsigned(10 downto 0) := (others => '0');
    signal ball_pos_y        : unsigned(10 downto 0) := (others => '0');
    signal is_paddle         : std_logic;
    signal paddle_hit_region : std_logic_vector(5 downto 0);
    signal sim_done          : boolean := false;

begin

    u_dut: entity work.paddle
        port map (
            clk               => clk,
            active_region     => active_region,
            center_x_pos      => center_x_pos,
            x_in              => x_in,
            y_in              => y_in,
            ball_pos_x        => ball_pos_x,
            ball_pos_y        => ball_pos_y,
            is_paddle         => is_paddle,
            paddle_hit_region => paddle_hit_region
        );

    clk <= not clk after CLK_PERIOD / 2 when not sim_done else '0';

    stim: process
        variable err_cnt : integer := 0;

        procedure check_paddle(
            act   : std_logic;
            cx    : natural;
            px    : natural;
            py    : natural;
            exp   : std_logic;
            msg   : string
        ) is
        begin
            active_region <= act;
            center_x_pos  <= to_unsigned(cx, 10);
            x_in          <= to_unsigned(px, 11);
            y_in          <= to_unsigned(py, 11);
            wait for 1 ns;
            if is_paddle /= exp then
                report "FAIL [" & msg & "]: expected is_paddle=" & std_logic'image(exp) &
                       ", got " & std_logic'image(is_paddle) severity error;
                err_cnt := err_cnt + 1;
            end if;
        end procedure check_paddle;

        procedure check_hit(
            cx  : natural;
            bx  : natural;
            by  : natural;
            exp : std_logic_vector(5 downto 0);
            msg : string
        ) is
        begin
            center_x_pos <= to_unsigned(cx, 10);
            ball_pos_x   <= to_unsigned(bx, 11);
            ball_pos_y   <= to_unsigned(by, 11);
            wait for 1 ns;
            if paddle_hit_region /= exp then
                report "FAIL [" & msg & "]: paddle_hit_region mismatch" severity error;
                err_cnt := err_cnt + 1;
            end if;
        end procedure check_hit;

    begin
        -- 1. Rendering bounds (center=320 => x in [300, 340), y >= 475)
        check_paddle('1', 320, 300, 475, '1', "Left edge of paddle");
        check_paddle('1', 320, 339, 479, '1', "Right/bottom edge of paddle");
        check_paddle('1', 320, 299, 475, '0', "Just left of paddle");
        check_paddle('1', 320, 340, 475, '0', "Just right of paddle");
        check_paddle('1', 320, 320, 474, '0', "Just above paddle");
        check_paddle('0', 320, 320, 475, '0', "Inactive region suppresses paddle");

        -- 2. Hit detection vertical threshold (y >= 465)
        check_hit(320, 317, 464, "000000", "Ball above paddle hit threshold");
        check_hit(320, 289, 465, "000000", "Ball left of all hit regions");
        check_hit(320, 340, 465, "000000", "Ball right of all hit regions");

        -- 3. All 6 hit regions around center_x_pos = 320
        check_hit(320, 290, 465, "100000", "Region 5 start [cx-30, cx-20)");
        check_hit(320, 299, 465, "100000", "Region 5 end");
        check_hit(320, 300, 465, "010000", "Region 4 start [cx-20, cx-10)");
        check_hit(320, 309, 465, "010000", "Region 4 end");
        check_hit(320, 310, 465, "001000", "Region 3 start [cx-10, cx-5)");
        check_hit(320, 314, 465, "001000", "Region 3 end");
        check_hit(320, 315, 465, "000100", "Region 2 start [cx-5, cx)");
        check_hit(320, 319, 465, "000100", "Region 2 end");
        check_hit(320, 320, 465, "000010", "Region 1 start [cx, cx+10)");
        check_hit(320, 329, 465, "000010", "Region 1 end");
        check_hit(320, 330, 465, "000001", "Region 0 start [cx+10, cx+20)");
        check_hit(320, 339, 465, "000001", "Region 0 end");

        if err_cnt = 0 then
            report "PASS: tb_paddle completed with 0 errors." severity note;
        else
            report "FAIL: tb_paddle failed with " & integer'image(err_cnt) & " errors." severity failure;
        end if;

        sim_done <= true;
        wait;
    end process stim;

end architecture sim;
