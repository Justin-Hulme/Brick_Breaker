library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity paddle is
  port (
    clk : std_logic;
    center_x_pos : unsigned(9 downto 0);
    x_in : in unsigned(10 downto 0);
    y_in : in unsigned(10 downto 0);
    is_paddle : out std_logic
  ) ;
end paddle ;

architecture arch of paddle is
    constant half_paddle : unsigned(4 downto 0) := "10100";
    constant height : unsigned(8 downto 0) := "000000101";
begin

    is_paddle <= '1' when (
        (x_in >= center_x_pos - half_paddle) and 
        (x_in < center_x_pos + half_paddle) and
        (y_in >= 480 - height)
    ) else '0';

end architecture ; -- arch