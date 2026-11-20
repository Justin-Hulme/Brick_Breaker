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
        active_region : in std_logic;
        frame_done : in std_logic;
        -- hit_vertical : out std_logic;
        -- hit_horizontal : out std_logic;
        is_brick : out std_logic;
        is_mortar : out std_logic
    ) ;
end entity brick ;

architecture fsm of brick is
    constant brick_width : signed(4 downto 0) := "01111";
    constant brick_height : signed(3 downto 0 ) := "0111";
begin

    is_brick <= '1' when (
        (active_region = '1') and 
        (x_in >= x_pos) and 
        (x_in < x_pos + brick_width) and
        (y_in >= y_pos) and
        (y_in < y_pos + brick_height)
    ) else '0';

    is_mortar <= '1' when (
        (active_region = '1') and 
        (y_in < 239) and ( -- to prevent drawing mortar on the bottom row
            (x_in = x_pos + brick_width) or
            (y_in = y_pos + brick_height)
        )
    ) else '0';

end architecture ; -- gen