library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity counter is
	generic (
		COUNT_TO : integer := 0
	);
	
	port (
		clk : in std_logic;
		rst_l : in std_logic;
		
		count_en : in std_logic;			-- incoming count signal
		count_hit : out std_logic;			-- outgoing count signal
		count : out natural range 0 to COUNT_TO
	);
end entity counter;

architecture behavioral of counter is
	signal to_count : natural range 0 to CoUnT_tO;
	
begin

	count <= to_count;

	process (clk, rst_l) begin
		if rst_l = '0' then
			to_count <= 0;
			count_hit <= '0';
			
		elsif rising_edge(clk) then
			count_hit <= '0';
			if count_en = '1' then
				if to_count < COUNT_TO - 1 then
					to_count <= to_count + 1;
				else
					to_count <= 0;
					count_hit <= '1';
				end if;
			end if;
		end if;
	end process;

end architecture behavioral;