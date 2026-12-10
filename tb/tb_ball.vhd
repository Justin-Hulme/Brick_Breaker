library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_ball is
end entity tb_ball;

architecture sim of tb_ball is

    constant CLK_PERIOD : time := 40 ns;

    signal clk_25            : std_logic := '0';
    signal rst_l             : std_logic := '0';
    signal active_region     : std_logic := '1';
    signal frame_done        : std_logic := '0';
    signal request_ball      : std_logic := '0';
    signal x_in              : unsigned(10 downto 0) := (others => '0');
    signal y_in              : unsigned(10 downto 0) := (others => '0');
    signal hit_vertical      : std_logic := '0';
    signal hit_horizontal    : std_logic := '0';
    signal paddle_hit_region : std_logic_vector(5 downto 0) := (others => '0');

    signal ball_pos_x        : unsigned(10 downto 0);
    signal ball_pos_y        : unsigned(10 downto 0);
    signal is_ball           : std_logic;
    signal balls_remaining   : std_logic_vector(4 downto 0);
    signal sound_selection   : unsigned(1 downto 0);
    signal sound_trigger     : std_logic;

    signal sim_done          : boolean := false;

begin

    u_dut: entity work.ball
        port map (
            clk_25            => clk_25,
            rst_l             => rst_l,
            active_region     => active_region,
            frame_done        => frame_done,
            request_ball      => request_ball,
            x_in              => x_in,
            y_in              => y_in,
            hit_vertical      => hit_vertical,
            hit_horizontal    => hit_horizontal,
            paddle_hit_region => paddle_hit_region,
            ball_pos_x        => ball_pos_x,
            ball_pos_y        => ball_pos_y,
            is_ball           => is_ball,
            balls_remaining   => balls_remaining,
            sound_selection   => sound_selection,
            sound_trigger     => sound_trigger
        );

    clk_25 <= not clk_25 after CLK_PERIOD / 2 when not sim_done else '0';

    stim: process
        variable err_cnt : integer := 0;

        procedure check_pos(exp_x : natural; exp_y : natural; msg : string) is
        begin
            if to_integer(ball_pos_x) /= exp_x or to_integer(ball_pos_y) /= exp_y then
                report "FAIL [" & msg & "]: expected (" & integer'image(exp_x) & "," &
                       integer'image(exp_y) & "), got (" & integer'image(to_integer(ball_pos_x)) &
                       "," & integer'image(to_integer(ball_pos_y)) & ")" severity error;
                err_cnt := err_cnt + 1;
            end if;
        end procedure check_pos;

        procedure check_sound(exp_sel : unsigned(1 downto 0); msg : string) is
        begin
            if sound_trigger /= '1' or sound_selection /= exp_sel then
                report "FAIL [" & msg & "]: expected sound_trigger=1 and matching selection" severity error;
                err_cnt := err_cnt + 1;
            end if;
        end procedure check_sound;

        procedure step_frame is
        begin
            frame_done <= '1';
            wait until rising_edge(clk_25);
            wait for 1 ns;
            frame_done <= '0';
        end procedure step_frame;

        procedure launch_ball is
        begin
            request_ball <= '1';
            wait until rising_edge(clk_25);
            wait for 1 ns;
            request_ball <= '0';
        end procedure launch_ball;

    begin
        -- 1. Reset state & pixel rendering
        rst_l         <= '0';
        active_region <= '1';
        wait until rising_edge(clk_25);
        wait for 1 ns;
        check_pos(315, 245, "Reset ball position");
        if balls_remaining /= "11111" then
            report "FAIL [Reset]: expected balls_remaining=11111" severity error;
            err_cnt := err_cnt + 1;
        end if;
        rst_l <= '1';
        wait until rising_edge(clk_25);
        wait for 1 ns;

        x_in <= to_unsigned(315, 11);
        y_in <= to_unsigned(245, 11);
        wait for 1 ns;
        if is_ball /= '1' then
            report "FAIL [Render]: expected is_ball=1 at (315,245)" severity error;
            err_cnt := err_cnt + 1;
        end if;
        x_in <= to_unsigned(325, 11);
        wait for 1 ns;
        if is_ball /= '0' then
            report "FAIL [Render]: expected is_ball=0 at (325,245)" severity error;
            err_cnt := err_cnt + 1;
        end if;

        -- 2. Launch ball 1 (vy = +4)
        launch_ball;
        if balls_remaining /= "01111" then
            report "FAIL [Launch 1]: expected balls_remaining=01111" severity error;
            err_cnt := err_cnt + 1;
        end if;
        step_frame;
        check_pos(315, 249, "First frame motion vy=+4");

        -- 3. Paddle hit region 0 (vx=+4, vy=-2, sound="00")
        paddle_hit_region <= "000001";
        step_frame;
        paddle_hit_region <= "000000";
        check_pos(319, 247, "Paddle hit immediate position shift");
        check_sound("00", "Paddle hit sound");

        -- Verify sound_trigger returns to 0 next clock
        wait until rising_edge(clk_25);
        wait for 1 ns;
        if sound_trigger /= '0' then
            report "FAIL [Sound pulse]: sound_trigger did not clear after 1 clock" severity error;
            err_cnt := err_cnt + 1;
        end if;

        -- 4. Vertical brick hit (vx flips +4 -> -4, sound="10")
        hit_vertical <= '1';
        step_frame;
        hit_vertical <= '0';
        check_pos(315, 245, "Vertical brick bounce position");
        check_sound("10", "Vertical brick hit sound");

        -- 5. Step frames until left wall bounce (x <= 0, sound="01")
        for f in 1 to 80 loop
            step_frame;
            if sound_trigger = '1' then
                exit;
            end if;
        end loop;
        check_sound("01", "Left wall bounce sound");
        check_pos(0, 87, "Left wall clamped x=0");

        -- 6. Horizontal brick hit (vy flips -2 -> +2, sound="10")
        hit_horizontal <= '1';
        step_frame;
        hit_horizontal <= '0';
        check_sound("10", "Horizontal brick hit sound");

        -- 7. Step frames through right wall bounce (x=630, y=403), then drain past y=480
        for f in 1 to 170 loop
            step_frame;
            if sound_trigger = '1' then
                exit;
            end if;
        end loop;
        check_sound("01", "Right wall bounce sound");
        check_pos(630, 403, "Right wall clamped x=630");

        for f in 1 to 50 loop
            step_frame;
            if sound_trigger = '1' then
                exit;
            end if;
        end loop;
        check_sound("11", "Drain sound");
        check_pos(315, 245, "Ball returned to start after drain");

        -- 8. Drain remaining 4 balls and verify game_over hides ball and blocks launch
        for b in 2 to 5 loop
            launch_ball;
            for f in 1 to 70 loop
                step_frame;
                if sound_trigger = '1' then
                    exit;
                end if;
            end loop;
            check_sound("11", "Drain ball #" & integer'image(b));
        end loop;

        if balls_remaining /= "00000" then
            report "FAIL [Game over]: expected balls_remaining=00000" severity error;
            err_cnt := err_cnt + 1;
        end if;

        x_in <= to_unsigned(315, 11);
        y_in <= to_unsigned(245, 11);
        wait for 1 ns;
        if is_ball /= '0' then
            report "FAIL [Game over]: expected is_ball=0 when game_over=1" severity error;
            err_cnt := err_cnt + 1;
        end if;

        launch_ball;
        step_frame;
        check_pos(315, 245, "Game over prevents launching new ball");

        if err_cnt = 0 then
            report "PASS: tb_ball completed with 0 errors." severity note;
        else
            report "FAIL: tb_ball failed with " & integer'image(err_cnt) & " errors." severity failure;
        end if;

        sim_done <= true;
        wait;
    end process stim;

end architecture sim;
