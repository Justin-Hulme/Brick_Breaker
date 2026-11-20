library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity vga_timing is
    port(
        clk : in std_logic;
        x_out : out unsigned(10 downto 0);
        y_out : out unsigned(10 downto 0);
        hsync : out std_logic;
        vsync : out std_logic;
        active_region : out std_logic;
        frame_done : out std_logic
    );
end entity vga_timing;

architecture timing of vga_timing is
    constant H_VISIBLE_AREA : unsigned(10 downto 0) := "01010000000"; -- 640
    constant H_FRONT_PORCH  : unsigned(10 downto 0) := "00000010000"; -- 16
    constant H_SYNC_PULSE   : unsigned(10 downto 0) := "00001100000"; -- 96
    constant H_BACK_PORCH   : unsigned(10 downto 0) := "00000110000"; -- 48
    constant H_WHOLE_LINE   : unsigned(10 downto 0) := "01100100000"; -- 800

    constant V_VISIBLE_AREA : unsigned(10 downto 0) := "00111100000"; -- 480
    constant V_FRONT_PORCH  : unsigned(10 downto 0) := "00000001010"; -- 10
    constant V_SYNC_PULSE   : unsigned(10 downto 0) := "00000000010"; -- 2
    constant V_BACK_PORCH   : unsigned(10 downto 0) := "00000100001"; -- 33
    constant V_WHOLE_FRAME  : unsigned(10 downto 0) := "01000001101"; -- 525

    signal x : unsigned(10 downto 0) := (others => '0');
    signal y : unsigned(10 downto 0) := (others => '0');
begin
    x_out <= x;
    y_out <= y;

    hsync <= '0' when (
        (x > H_VISIBLE_AREA + H_FRONT_PORCH) and 
        (x <= H_WHOLE_LINE - H_BACK_PORCH)
    ) else '1';

    vsync <= '0' when (
        (y > V_VISIBLE_AREA + V_FRONT_PORCH) and 
        (y <= V_WHOLE_FRAME - V_BACK_PORCH)
    ) else '1';
    
    active_region <= '1' when (
        x < H_VISIBLE_AREA and
        y < V_VISIBLE_AREA
    ) else '0';

    process (clk)
    begin
        if rising_edge(clk) then 
				frame_done <= '0';
            x <= x + 1;

            if (x >= H_WHOLE_LINE - 1) then
                x <= (others => '0');

                y <= y + 1;

                if (y >= V_WHOLE_FRAME - 1) then
                    y <= (others => '0');
                    frame_done <= '1';
                end if;
            end if;
        end if;
    end process;
    
end architecture timing;