library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity brick is
    generic(
        x_pos : signed(11 downto 0);
        y_pos : signed(11 downto 0);
        blank_brick : std_logic
    );
    port (
        clk : in std_logic;
        reset_l : in std_logic;
        x_in : in signed(11 downto 0);
        y_in : in signed(11 downto 0);
        ball_pos_x : in unsigned(10 downto 0);
        ball_pos_y : in unsigned(10 downto 0);
        last_ball_pos_x : in unsigned(10 downto 0);
        last_ball_pos_y : in unsigned(10 downto 0);
        active_region : in std_logic;
        frame_done : in std_logic;
        hit_vertical : out std_logic;
        hit_horizontal : out std_logic;
        is_brick : out std_logic;
        is_mortar : out std_logic
    ) ;
end entity brick ;

architecture fsm of brick is
    constant brick_width : signed(11 downto 0) := to_signed(15, 12);
    constant brick_height : signed(11 downto 0) := to_signed(7, 12);
    constant ball_diameter : signed(11 downto 0) := to_signed(10, 12);

    constant hit_box_x_left : signed(11 downto 0) := x_pos - ball_diameter;
    constant hit_box_x_right : signed(11 downto 0) := x_pos + brick_width;
    constant hit_box_y_top : signed(11 downto 0) := y_pos - ball_diameter;
    constant hit_box_y_bottom : signed(11 downto 0) := y_pos + brick_height;

    constant fall_speed : signed(11 downto 0) := to_signed(6, 12);
    
    signal brick_gone : std_logic := '0';

    signal signed_ball_pos_x : signed(11 downto 0);
    signal signed_ball_pos_y : signed(11 downto 0);
    signal signed_last_ball_pos_x : signed(11 downto 0);
    signal signed_last_ball_pos_y : signed(11 downto 0);

    signal y_offset : signed(11 downto 0) := (others => '0');
begin

    signed_ball_pos_x <= signed('0' & ball_pos_x);
    signed_ball_pos_y <= signed('0' & ball_pos_y);
    signed_last_ball_pos_x <= signed('0' & last_ball_pos_x);
    signed_last_ball_pos_y <= signed('0' & last_ball_pos_y);

    is_brick <= '1' when (
        (active_region = '1') and 
        (x_in >= x_pos) and 
        (x_in < x_pos + brick_width) and
        (y_in >= y_pos + y_offset) and
        (y_in < y_pos + y_offset + brick_height)
        and y_pos + y_offset < 480 and blank_brick = '0'
    ) else '0';

    is_mortar <= '1' when (
        (active_region = '1') and 
        (y_pos + brick_height < 239) and ( -- to prevent drawing mortar on the bottom row
            (x_in = x_pos + brick_width) or -- you still need to make sure that it is within the bounds of the brick
            (y_in = y_pos + brick_height)
        ) and y_pos + y_offset < 480 and blank_brick = '0'
    ) else '0';

    process(clk, reset_l)
    begin
        if reset_l = '0' then
            brick_gone <= '0';
            hit_vertical <= '0';
            hit_horizontal <= '0';
        elsif rising_edge(clk) then
            if frame_done = '1' then
                hit_vertical <= '0';
                hit_horizontal <= '0';

                if brick_gone = '1' then
                    if y_pos + y_offset < 480 then
                        y_offset <= y_offset + fall_speed;
                    end if;
                end if;
            end if;

            if brick_gone = '0' and blank_brick = '0' then
                -- if the brick has been hit
                if signed_ball_pos_x >= hit_box_x_left and signed_ball_pos_x < hit_box_x_right and
                signed_ball_pos_y >= hit_box_y_top and signed_ball_pos_y < hit_box_y_bottom then

                    brick_gone <= '1';

                    if signed_last_ball_pos_x < hit_box_x_left or signed_last_ball_pos_x >= hit_box_x_right then
                        hit_vertical <= '1';
                    end if;

                    if signed_last_ball_pos_y < hit_box_y_top or signed_last_ball_pos_y >= hit_box_y_bottom then
                        hit_horizontal <= '1';
                    end if;
                end if;
            end if;
        end if;
    end process;

end architecture ; -- gen