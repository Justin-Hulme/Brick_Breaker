library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity ball is
    port (
        clk_25 : in std_logic;
        rst_l : in std_logic;
        active_region : in std_logic;
        frame_done : in std_logic;
        request_ball : in std_logic;
        x_in : in unsigned(10 downto 0);
        y_in : in unsigned(10 downto 0);
        hit_vertical : in std_logic;
        hit_horizontal : in std_logic;
        paddle_hit_region : in std_logic_vector(5 downto 0);
        ball_pos_x : out unsigned(10 downto 0);
        ball_pos_y : out unsigned(10 downto 0);
        is_ball : out std_logic;
        balls_remaining : out std_logic_vector(4 downto 0);
        sound_selection : out unsigned(1 downto 0);
        sound_trigger : out std_logic
    );
end entity ball ;

architecture arch of ball is
    constant paddle_000001_x : signed(11 downto 0) := to_signed(4, 12);
    constant paddle_000001_y : signed(11 downto 0) := to_signed(-2, 12);

    constant paddle_000010_x : signed(11 downto 0) := to_signed(3, 12);
    constant paddle_000010_y : signed(11 downto 0) := to_signed(-3, 12);

    constant paddle_000100_x : signed(11 downto 0) := to_signed(1, 12);
    constant paddle_000100_y : signed(11 downto 0) := to_signed(-4, 12);

    constant paddle_001000_x : signed(11 downto 0) := -paddle_000100_x;
    constant paddle_001000_y : signed(11 downto 0) := paddle_000100_y;

    constant paddle_010000_x : signed(11 downto 0) := -paddle_000010_x;
    constant paddle_010000_y : signed(11 downto 0) := paddle_000010_y;

    constant paddle_100000_x : signed(11 downto 0) := -paddle_000001_x;
    constant paddle_100000_y : signed(11 downto 0) := paddle_000001_y;

    constant ball_radius : natural := 5;
    constant ball_diameter : natural := ball_radius * 2;

    constant ball_start_pos_x : signed(11 downto 0) := to_signed(320 - ball_radius, 12);
    constant ball_start_pos_y : signed(11 downto 0) := to_signed(240 + ball_radius, 12);

    signal x_in_signed : signed(11 downto 0);
    signal y_in_signed : signed(11 downto 0);

    signal velocity_x : signed(11 downto 0) := (others => '0');
    signal velocity_y : signed(11 downto 0) := (others => '0');

    signal internal_ball_pos_x : signed(11 downto 0) := ball_start_pos_x;
    signal internal_ball_pos_y : signed(11 downto 0) := ball_start_pos_y;

    signal ball_in_play : std_logic := '0';
    signal internal_balls_remaining : std_logic_vector(4 downto 0);

    signal game_over : std_logic := '0';
begin
    x_in_signed <= signed('0' & x_in);
    y_in_signed <= signed('0' & y_in);

    ball_pos_x <= unsigned(internal_ball_pos_x(10 downto 0));
    ball_pos_y <= unsigned(internal_ball_pos_y(10 downto 0));

    balls_remaining <= internal_balls_remaining;

    is_ball <= '1' when (
        (active_region = '1') and 
        (x_in_signed >= internal_ball_pos_x) and 
        (x_in_signed < internal_ball_pos_x + ball_diameter) and
        (y_in_signed >= internal_ball_pos_y) and
        (y_in_signed < internal_ball_pos_y + ball_diameter) and
		  game_over = '0'
    ) else '0';

    process (clk_25, rst_l)
        variable variable_ball_pos_x : signed(11 downto 0);
        variable variable_ball_pos_y : signed(11 downto 0);
    begin
        if rst_l = '0' then
            velocity_x <= (others => '0');
            velocity_y <= (others => '0');
            internal_ball_pos_x <= ball_start_pos_x;
            internal_ball_pos_y <= ball_start_pos_y;
            internal_balls_remaining <= "11111";
            ball_in_play <= '0';
            game_over <= '0';
        elsif rising_edge(clk_25) then
            sound_trigger <= '0';

            if request_ball = '1' and ball_in_play = '0' and game_over = '0' then
                ball_in_play <= '1';
                velocity_y <= to_signed(4, 12);
                internal_balls_remaining <= '0' & internal_balls_remaining(4 downto 1);
            end if;

            if frame_done = '1' then
                variable_ball_pos_x := internal_ball_pos_x + velocity_x;
                variable_ball_pos_y := internal_ball_pos_y + velocity_y;
    
                internal_ball_pos_x <= variable_ball_pos_x;
                internal_ball_pos_y <= variable_ball_pos_y;
    
                -- wall hit
                if variable_ball_pos_x <= 0 then
                    velocity_x <= -velocity_x;
                    internal_ball_pos_x <= (others => '0');
                    sound_selection <= "01";
                    sound_trigger <= '1';
                elsif variable_ball_pos_x > 640 - ball_diameter then
                    velocity_x <= -velocity_x;
                    internal_ball_pos_x <= to_signed(640 - ball_diameter, 12);
                    sound_selection <= "01";
                    sound_trigger <= '1';
                end if;

                -- paddle hit
                if paddle_hit_region(0) = '1' then
                    velocity_x <= paddle_000001_x;
                    velocity_y <= paddle_000001_y;
                    sound_selection <= "00";
                    sound_trigger <= '1';
                    internal_ball_pos_x <= internal_ball_pos_x + paddle_000001_x;
                    internal_ball_pos_y <= internal_ball_pos_y + paddle_000001_y;
                elsif paddle_hit_region(1) = '1' then
                    velocity_x <= paddle_000010_x;
                    velocity_y <= paddle_000010_y;
                    sound_selection <= "00";
                    sound_trigger <= '1';
                    internal_ball_pos_x <= internal_ball_pos_x + paddle_000010_x;
                    internal_ball_pos_y <= internal_ball_pos_y + paddle_000010_y;
                elsif paddle_hit_region(2) = '1' then
                    velocity_x <= paddle_000100_x;
                    velocity_y <= paddle_000100_y;
                    sound_selection <= "00";
                    sound_trigger <= '1';
                    internal_ball_pos_x <= internal_ball_pos_x + paddle_000100_x;
                    internal_ball_pos_y <= internal_ball_pos_y + paddle_000100_y;
                elsif paddle_hit_region(3) = '1' then
                    velocity_x <= paddle_001000_x;
                    velocity_y <= paddle_001000_y;
                    sound_selection <= "00";
                    sound_trigger <= '1';
                    internal_ball_pos_x <= internal_ball_pos_x + paddle_001000_x;
                    internal_ball_pos_y <= internal_ball_pos_y + paddle_001000_y;
                elsif paddle_hit_region(4) = '1' then
                    velocity_x <= paddle_010000_x;
                    velocity_y <= paddle_010000_y;
                    sound_selection <= "00";
                    sound_trigger <= '1';
                    internal_ball_pos_x <= internal_ball_pos_x + paddle_010000_x;
                    internal_ball_pos_y <= internal_ball_pos_y + paddle_010000_y;
                elsif paddle_hit_region(5) = '1' then
                    velocity_x <= paddle_100000_x;
                    velocity_y <= paddle_100000_y;
                    sound_selection <= "00";
                    sound_trigger <= '1';
                    internal_ball_pos_x <= internal_ball_pos_x + paddle_100000_x;
                    internal_ball_pos_y <= internal_ball_pos_y + paddle_100000_y;
                end if;

                -- horizontal brick hit
                if hit_horizontal = '1' then
                    velocity_y <= -velocity_y;
                    sound_selection <= "10";
                    sound_trigger <= '1';
                    internal_ball_pos_x <= internal_ball_pos_x + velocity_x;
                    internal_ball_pos_y <= internal_ball_pos_y - velocity_y;
                end if;

                -- vertical brick hit
                if hit_vertical = '1' then
                    velocity_x <= -velocity_x;
                    sound_selection <= "10";
                    sound_trigger <= '1';
                    internal_ball_pos_x <= internal_ball_pos_x - velocity_x;
                    internal_ball_pos_y <= internal_ball_pos_y + velocity_y;
                end if;

                -- ceiling hit
                if variable_ball_pos_y <= 0 then
                    velocity_y <= -velocity_y;
                    internal_ball_pos_y <= (others => '0');
                    sound_selection <= "01";
                    sound_trigger <= '1';
                -- off the edge
                elsif variable_ball_pos_y > 480 then
                    velocity_y <= (others => '0');
                    velocity_x <= (others => '0');
                    internal_ball_pos_x <= ball_start_pos_x;
                    internal_ball_pos_y <= ball_start_pos_y;
                    ball_in_play <= '0';
                    sound_selection <= "11";
                    sound_trigger <= '1';

                    if internal_balls_remaining = "00000" then
                        game_over <= '1';
                    end if;
                end if;
            end if;
        end if;
    end process;

end architecture arch; -- arch