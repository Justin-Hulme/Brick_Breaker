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
        paddle_hit_region : in std_logic_vector(4 downto 0);
        ball_pos_x : out unsigned(10 downto 0);
        ball_pos_y : out unsigned(10 downto 0);
        is_ball : out std_logic;
        balls_remaining : out std_logic_vector(4 downto 0)
    );
end entity ball ;

architecture arch of ball is
    constant paddle_00001_x : signed(11 downto 0) := to_signed(3, 12);
    constant paddle_00001_y : signed(11 downto 0) := to_signed(-2, 12);

    constant paddle_00010_x : signed(11 downto 0) := to_signed(2, 12);
    constant paddle_00010_y : signed(11 downto 0) := to_signed(-3, 12);

    constant paddle_00100_x : signed(11 downto 0) := to_signed(0, 12);
    constant paddle_00100_y : signed(11 downto 0) := to_signed(-4, 12);

    constant paddle_01000_x : signed(11 downto 0) := -paddle_00001_x;
    constant paddle_01000_y : signed(11 downto 0) := paddle_00001_y;

    constant paddle_10000_x : signed(11 downto 0) := -paddle_00010_x;
    constant paddle_10000_y : signed(11 downto 0) := paddle_00010_y;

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
        (y_in_signed < internal_ball_pos_y + ball_diameter)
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
        elsif rising_edge(clk_25) then
            if request_ball = '1' and ball_in_play = '0' then
                ball_in_play <= '1';
                velocity_y <= to_signed(4, 12);
                internal_balls_remaining <= '0' & internal_balls_remaining(4 downto 1);
            end if;

            if frame_done = '1' then
                variable_ball_pos_x := internal_ball_pos_x + velocity_x;
                variable_ball_pos_y := internal_ball_pos_y + velocity_y;
    
                internal_ball_pos_x <= variable_ball_pos_x;
                internal_ball_pos_y <= variable_ball_pos_y;
    
                if variable_ball_pos_x <= 0 then
                    velocity_x <= -velocity_x;
                    internal_ball_pos_x <= (others => '0');
                elsif variable_ball_pos_x > 640 - ball_diameter then
                    velocity_x <= -velocity_x;
                    internal_ball_pos_x <= to_signed(640 - ball_diameter, 12);
                end if;

                if paddle_hit_region(0) = '1' then
                    velocity_x <= paddle_00001_x;
                    velocity_y <= paddle_00001_y;
                elsif paddle_hit_region(1) = '1' then
                    velocity_x <= paddle_00010_x;
                    velocity_y <= paddle_00010_y;
                elsif paddle_hit_region(2) = '1' then
                    velocity_x <= paddle_00100_x;
                    velocity_y <= paddle_00100_y;
                elsif paddle_hit_region(3) = '1' then
                    velocity_x <= paddle_01000_x;
                    velocity_y <= paddle_01000_y;
                elsif paddle_hit_region(4) = '1' then
                    velocity_x <= paddle_10000_x;
                    velocity_y <= paddle_10000_y;
                end if;

                if hit_horizontal = '1' then
                    velocity_y <= -velocity_y;
                end if;

                if hit_vertical = '1' then
                    velocity_x <= -velocity_x;
                end if;

                if variable_ball_pos_y <= 0 then
                    velocity_y <= -velocity_y;
                    internal_ball_pos_y <= (others => '0');
                elsif variable_ball_pos_y > 480 then
                    velocity_y <= (others => '0');
                    velocity_x <= (others => '0');
                    internal_ball_pos_x <= ball_start_pos_x;
                    internal_ball_pos_y <= ball_start_pos_y;
                    ball_in_play <= '0';
                end if;
            end if;
        end if;
    end process;

end architecture arch; -- arch