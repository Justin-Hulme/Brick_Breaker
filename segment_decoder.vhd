library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity segment_decoder is
	port (
		num_in : in natural range 0 to 15;
		decimal_in : in std_logic;
		seg_out : out std_logic_vector (7 downto 0)
	);
end entity segment_decoder;

architecture other_crap of segment_decoder is
	type SEG_ROM_ARRAY is array (0 to 15) of std_logic_vector (6 downto 0);
	constant seg_rom : SEG_ROM_ARRAY := (
		"1000000",
		"1111001",
		"0100100",
		"0110000",
		"0011001",
		"0010010",
		"0000010",
		"1111000",
		"0000000",
		"0011000",
		"0001000",
		"0000011",
		"1000110",
		"0100001",
		"0000110",
		"0001110"
	);

begin
	seg_out <= (not decimal_in) & seg_rom(num_in);
end architecture other_crap;