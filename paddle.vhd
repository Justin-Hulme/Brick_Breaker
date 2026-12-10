library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity paddle is
    port (
        clk : in std_logic;
        active_region : in std_logic;
        center_x_pos : in unsigned(9 downto 0);
        x_in : in unsigned(10 downto 0);
        y_in : in unsigned(10 downto 0);
        ball_pos_x : in unsigned(10 downto 0);
        ball_pos_y : in unsigned(10 downto 0);
        is_paddle : out std_logic;
        paddle_hit_region : out std_logic_vector(5 downto 0)
    ) ;
end paddle ;

architecture arch of paddle is
    constant half_paddle : unsigned(4 downto 0) := "10100";
    constant height : unsigned(8 downto 0) := "000000101";
begin

    is_paddle <= '1' when (
        (x_in >= center_x_pos - half_paddle) and 
        (x_in < center_x_pos + half_paddle) and
        (y_in >= 480 - height) and 
        active_region = '1'
    ) else '0';

    process(ball_pos_x, ball_pos_y, center_x_pos)
    begin
        paddle_hit_region <= (others => '0');

        if ball_pos_y >= 480-5-10 then -- touching or in the paddle
            if ball_pos_x >= center_x_pos - 30    and ball_pos_x < center_x_pos - 20 then -- left left region
                paddle_hit_region <= "100000";
            elsif ball_pos_x >= center_x_pos - 20 and ball_pos_x < center_x_pos - 10 then -- left region
                paddle_hit_region <= "010000";
            elsif ball_pos_x >= center_x_pos - 10 and ball_pos_x < center_x_pos - 5  then -- center left region
                paddle_hit_region <= "001000";
            elsif ball_pos_x >= center_x_pos - 5  and ball_pos_x < center_x_pos + 0  then -- center right region
                paddle_hit_region <= "000100";
            elsif ball_pos_x >= center_x_pos + 0  and ball_pos_x < center_x_pos + 10 then -- center region
                paddle_hit_region <= "000010";
            elsif ball_pos_x >= center_x_pos + 10 and ball_pos_x < center_x_pos + 20 then -- right right region
                paddle_hit_region <= "000001";
            end if;
        end if;
    end process;

end architecture ; -- arch