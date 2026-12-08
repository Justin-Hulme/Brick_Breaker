library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity clk_en_gen is
    port (
        clk        : in  std_logic;
        rst_l      : in  std_logic;
        i2s_clk_en : out std_logic;
        apu_clk_en : out std_logic
    );
end entity clk_en_gen;

architecture arch of clk_en_gen is
    constant PHASE_INCREMENT : natural := 1789773;
    constant MODULUS         : natural := 25174966;

    signal i2s_counter : unsigned(1 downto 0)  := (others => '0');
    signal apu_counter : unsigned(24 downto 0) := (others => '0');
begin

    i2s_enable: process(clk)
    begin
        if rising_edge(clk) then
            if rst_l = '0' then
                i2s_counter <= (others => '0');
                i2s_clk_en  <= '0';
            else
                i2s_counter <= i2s_counter + 1;

                if i2s_counter = 3 then
                    i2s_clk_en <= '1';
                else
                    i2s_clk_en <= '0';
                end if;
            end if;
        end if;
    end process i2s_enable;

    apu_enable: process(clk)
    begin
        if rising_edge(clk) then
            if rst_l = '0' then
                apu_counter <= (others => '0');
                apu_clk_en  <= '0';
            else
                apu_clk_en <= '0';

                if apu_counter >= MODULUS then
                    apu_counter <= apu_counter - MODULUS + PHASE_INCREMENT;
                    apu_clk_en  <= '1';
                else
                    apu_counter <= apu_counter + PHASE_INCREMENT;
                end if;
            end if;
        end if;
    end process apu_enable;

end architecture arch;
