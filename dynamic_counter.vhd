library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity dynamic_counter is
    generic (
		MAX_COUNT : integer := 0
	);

    port (
		clk : in std_logic;
		rst_l : in std_logic;
        clear : in std_logic;
		count_to : in natural range 0 to MAX_COUNT;
		count_en : in std_logic;
		count_hit : out std_logic;
		count : out natural range 0 to MAX_COUNT
	);
end dynamic_counter ;

architecture arch of dynamic_counter is
    signal count_internal : natural range 0 to MAX_COUNT;
begin
    count <= count_internal;

    process(clk, rst_l)
    begin
        if rst_l = '0' then
            count_internal <= 0;
            count_hit <= '0';
        elsif rising_edge(clk) then
            count_hit <= '0';

            if clear = '1' then
                count_internal <= 0;
            elsif count_en = '1' then
                if count_internal < count_to then
                    count_internal <= count_internal + 1;
                else
                    count_internal <= 0;
                    count_hit <= '1';
                end if;
            end if;
        end if;
    end process;
end architecture ; -- arch