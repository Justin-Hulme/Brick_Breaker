library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_brick is
end entity tb_brick;

architecture sim of tb_brick is

    constant CLK_PERIOD : time := 40 ns;

    signal clk             : std_logic := '0';
    signal reset_l         : std_logic := '0';
    signal x_in            : signed(11 downto 0) := (others => '0');
    signal y_in            : signed(11 downto 0) := (others => '0');
    signal ball_pos_x      : unsigned(10 downto 0) := (others => '0');
    signal ball_pos_y      : unsigned(10 downto 0) := (others => '0');
    signal last_ball_pos_x : unsigned(10 downto 0) := (others => '0');
    signal last_ball_pos_y : unsigned(10 downto 0) := (others => '0');
    signal active_region   : std_logic := '1';
    signal frame_done      : std_logic := '0';

    signal hit_vertical    : std_logic;
    signal hit_horizontal  : std_logic;
    signal is_brick        : std_logic;
    signal is_mortar       : std_logic;
    signal is_brick_gone   : std_logic;

    signal blank_hit_v     : std_logic;
    signal blank_hit_h     : std_logic;
    signal blank_is_brick  : std_logic;
    signal blank_is_mortar : std_logic;
    signal blank_gone      : std_logic;

    signal sim_done        : boolean := false;

begin

    -- Active brick at (x=32..47, y=16..23), ROW_INDEX=2
    -- Hitbox: x in [22, 47), y in [6, 23)
    u_dut: entity work.brick
        generic map (
            x_pos       => to_signed(32, 12),
            y_pos       => to_signed(16, 12),
            blank_brick => '0'
        )
        port map (
            clk             => clk,
            reset_l         => reset_l,
            x_in            => x_in,
            y_in            => y_in,
            ball_pos_x      => ball_pos_x,
            ball_pos_y      => ball_pos_y,
            last_ball_pos_x => last_ball_pos_x,
            last_ball_pos_y => last_ball_pos_y,
            active_region   => active_region,
            frame_done      => frame_done,
            hit_vertical    => hit_vertical,
            hit_horizontal  => hit_horizontal,
            is_brick        => is_brick,
            is_mortar       => is_mortar,
            is_brick_gone   => is_brick_gone
        );

    -- Blank brick at same position to verify blank_brick='1' suppresses rendering and hits
    u_blank: entity work.brick
        generic map (
            x_pos       => to_signed(32, 12),
            y_pos       => to_signed(16, 12),
            blank_brick => '1'
        )
        port map (
            clk             => clk,
            reset_l         => reset_l,
            x_in            => x_in,
            y_in            => y_in,
            ball_pos_x      => ball_pos_x,
            ball_pos_y      => ball_pos_y,
            last_ball_pos_x => last_ball_pos_x,
            last_ball_pos_y => last_ball_pos_y,
            active_region   => active_region,
            frame_done      => frame_done,
            hit_vertical    => blank_hit_v,
            hit_horizontal  => blank_hit_h,
            is_brick        => blank_is_brick,
            is_mortar       => blank_is_mortar,
            is_brick_gone   => blank_gone
        );

    clk <= not clk after CLK_PERIOD / 2 when not sim_done else '0';

    stim: process
        variable err_cnt : integer := 0;

        procedure check_bit(actual : std_logic; exp : std_logic; msg : string) is
        begin
            if actual /= exp then
                report "FAIL [" & msg & "]: expected " & std_logic'image(exp) &
                       ", got " & std_logic'image(actual) severity error;
                err_cnt := err_cnt + 1;
            end if;
        end procedure check_bit;

        procedure set_pixel(px : integer; py : integer) is
        begin
            x_in <= to_signed(px, 12);
            y_in <= to_signed(py, 12);
            wait for 1 ns;
        end procedure set_pixel;

        procedure pulse_frame_done is
        begin
            frame_done <= '1';
            wait until rising_edge(clk);
            wait for 1 ns;
            frame_done <= '0';
        end procedure pulse_frame_done;

    begin
        -- 1. Reset check
        reset_l         <= '0';
        active_region   <= '1';
        frame_done      <= '0';
        ball_pos_x      <= to_unsigned(0, 11);
        ball_pos_y      <= to_unsigned(0, 11);
        last_ball_pos_x <= to_unsigned(0, 11);
        last_ball_pos_y <= to_unsigned(0, 11);
        wait until rising_edge(clk);
        wait for 1 ns;
        check_bit(is_brick_gone, '0', "Reset brick_gone=0");
        check_bit(hit_vertical, '0', "Reset hit_vertical=0");
        check_bit(hit_horizontal, '0', "Reset hit_horizontal=0");
        reset_l <= '1';
        wait until rising_edge(clk);
        wait for 1 ns;

        -- 2. Intact brick rendering & mortar checks
        set_pixel(32, 16);
        check_bit(is_brick, '1', "Top-left interior is_brick=1");
        check_bit(is_mortar, '0', "Top-left interior is_mortar=0");
        check_bit(blank_is_brick, '0', "Blank brick suppresses is_brick");

        set_pixel(47, 18); -- right mortar (x = 32 + 15)
        check_bit(is_brick, '1', "Right edge is_brick=1");
        check_bit(is_mortar, '1', "Right edge is_mortar=1");
        check_bit(blank_is_mortar, '0', "Blank brick suppresses is_mortar");

        set_pixel(35, 23); -- bottom mortar (y = 16 + 7, y(2 downto 0) = "111")
        check_bit(is_brick, '1', "Bottom edge is_brick=1");
        check_bit(is_mortar, '1', "Bottom edge is_mortar=1");

        set_pixel(31, 16);
        check_bit(is_brick, '0', "Left of brick is_brick=0");
        set_pixel(48, 16);
        check_bit(is_brick, '0', "Right of brick is_brick=0");
        set_pixel(35, 15);
        check_bit(is_brick, '0', "Above brick is_brick=0");
        set_pixel(35, 24);
        check_bit(is_brick, '0', "Below brick is_brick=0");

        -- 3. Horizontal collision (ball entered from above: last_y=4 < 6, curr=(35, 8))
        last_ball_pos_x <= to_unsigned(35, 11);
        last_ball_pos_y <= to_unsigned(4, 11);
        ball_pos_x      <= to_unsigned(35, 11);
        ball_pos_y      <= to_unsigned(8, 11);
        wait until rising_edge(clk);
        wait for 1 ns;
        check_bit(is_brick_gone, '1', "Horizontal hit sets brick_gone=1");
        check_bit(hit_horizontal, '1', "Horizontal hit sets hit_horizontal=1");
        check_bit(hit_vertical, '0', "Horizontal hit keeps hit_vertical=0");
        check_bit(blank_hit_h, '0', "Blank brick ignores hit_horizontal");

        -- 4. Frame advance clears hit strobes & advances fall_steps by 4px
        pulse_frame_done;
        check_bit(hit_horizontal, '0', "frame_done clears hit_horizontal");
        check_bit(hit_vertical, '0', "frame_done keeps hit_vertical=0");

        set_pixel(35, 18); -- previously inside (16..23), now above fallen brick (20..27)
        check_bit(is_brick, '0', "After 1 fall step, y=18 is empty");
        set_pixel(35, 20);
        check_bit(is_brick, '1', "After 1 fall step, y=20 is inside fallen brick");
        set_pixel(35, 27);
        check_bit(is_brick, '1', "After 1 fall step, y=27 is bottom of fallen brick");

        -- Verify fallen/gone brick does not re-trigger collision
        wait until rising_edge(clk);
        wait for 1 ns;
        check_bit(hit_horizontal, '0', "Gone brick does not re-trigger hit_horizontal");
        check_bit(hit_vertical, '0', "Gone brick does not re-trigger hit_vertical");

        -- 5. Reset restores brick and verify vertical collision (entered from left)
        ball_pos_x      <= to_unsigned(0, 11);
        ball_pos_y      <= to_unsigned(0, 11);
        last_ball_pos_x <= to_unsigned(0, 11);
        last_ball_pos_y <= to_unsigned(0, 11);
        reset_l         <= '0';
        wait until rising_edge(clk);
        wait for 1 ns;
        reset_l <= '1';
        wait until rising_edge(clk);
        wait for 1 ns;

        check_bit(is_brick_gone, '0', "Second reset restores brick_gone=0");
        set_pixel(35, 16);
        check_bit(is_brick, '1', "Second reset restores brick to y=16");

        last_ball_pos_x <= to_unsigned(20, 11); -- < hit_box_x_left (22)
        last_ball_pos_y <= to_unsigned(10, 11); -- inside [6, 23)
        ball_pos_x      <= to_unsigned(23, 11);
        ball_pos_y      <= to_unsigned(10, 11);
        wait until rising_edge(clk);
        wait for 1 ns;
        check_bit(is_brick_gone, '1', "Vertical hit sets brick_gone=1");
        check_bit(hit_vertical, '1', "Vertical hit sets hit_vertical=1");
        check_bit(hit_horizontal, '0', "Vertical hit keeps hit_horizontal=0");

        if err_cnt = 0 then
            report "PASS: tb_brick completed with 0 errors." severity note;
        else
            report "FAIL: tb_brick failed with " & integer'image(err_cnt) & " errors." severity failure;
        end if;

        sim_done <= true;
        wait;
    end process stim;

end architecture sim;
