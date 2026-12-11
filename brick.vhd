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
        is_mortar : out std_logic;
        is_brick_gone : out std_logic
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

    constant ROW_INDEX : unsigned(6 downto 0) := unsigned(y_pos(9 downto 3));
    
    signal brick_gone : std_logic := '0';

    signal signed_ball_pos_x : signed(11 downto 0);
    signal signed_ball_pos_y : signed(11 downto 0);
    signal signed_last_ball_pos_x : signed(11 downto 0);
    signal signed_last_ball_pos_y : signed(11 downto 0);

    signal is_brick_internal : std_logic;

    signal fall_steps : unsigned(6 downto 0) := (others => '0');
    signal y_row_shifted : unsigned(7 downto 0);
begin

    is_brick_internal <= is_brick;
    is_brick_gone <= brick_gone and not blank_brick;

    signed_ball_pos_x <= signed('0' & ball_pos_x);
    signed_ball_pos_y <= signed('0' & ball_pos_y);
    signed_last_ball_pos_x <= signed('0' & last_ball_pos_x);
    signed_last_ball_pos_y <= signed('0' & last_ball_pos_y);

    y_row_shifted <= unsigned(y_in(9 downto 2)) - ('0' & fall_steps);

    is_brick <= '1' when (
        -- (active_region = '1') and 
        (x_in >= x_pos) and 
        (x_in <= x_pos + brick_width) and
        (y_row_shifted(7 downto 1) = ROW_INDEX) and
        blank_brick = '0'
    ) else '0';

    is_mortar <= '1' when (
        is_brick_internal = '1' and 
        ( -- to prevent drawing mortar on the bottom row
            (x_in = x_pos + brick_width) or -- you still need to make sure that it is within the bounds of the brick
            ((y_row_shifted(0) = '1') and (y_in(1 downto 0) = "11"))
        )
    ) else '0';

    process(clk, reset_l)
    begin
        if reset_l = '0' then
            brick_gone <= '0';
            hit_vertical <= '0';
            hit_horizontal <= '0';
            fall_steps <= (others => '0');
        elsif rising_edge(clk) then
            if frame_done = '1' then
                hit_vertical <= '0';
                hit_horizontal <= '0';

                if brick_gone = '1' and fall_steps < to_unsigned((60 - to_integer(ROW_INDEX))*2, 7) then
                    fall_steps <= fall_steps + 1;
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
            else
                brick_gone <= '1';
            end if;
        end if;
    end process;

end architecture ; -- gen