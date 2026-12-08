library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity frame_counter is
    port (
        clk            : in  std_logic;
        rst_l          : in  std_logic;
        clk_en         : in  std_logic;
        addr_in        : in  unsigned(4 downto 0);
        data_in        : in  std_logic_vector(7 downto 0);
        wr_en          : in  std_logic;
        q_frame_strobe : out std_logic := '0';
        h_frame_strobe : out std_logic := '0'
    );
end entity frame_counter;

architecture arch of frame_counter is
    signal mode        : std_logic            := '0';
    signal cycle_count : unsigned(15 downto 0) := (others => '0');
begin

process (clk, rst_l)
begin
    if rst_l = '0' then
        mode <= '0';
        cycle_count <= X"0000";
        q_frame_strobe <= '0';
        h_frame_strobe <= '0';
    elsif rising_edge(clk) then
        q_frame_strobe <= '0';
        h_frame_strobe <= '0';

        if clk_en = '1' then
            cycle_count <= cycle_count + 1;

            if mode = '0' then
                if cycle_count = 3728 then
                    q_frame_strobe <= '1';
                elsif cycle_count = 7456 then
                    q_frame_strobe <= '1';
                    h_frame_strobe <= '1';
                elsif cycle_count = 11185 then
                    q_frame_strobe <= '1';
                elsif cycle_count >= 14914 then
                    q_frame_strobe <= '1';
                    h_frame_strobe <= '1';
                    cycle_count <= X"0000";
                end if;
            else
                if cycle_count = 3728 then
                    q_frame_strobe <= '1';
                elsif cycle_count = 7456 then
                    q_frame_strobe <= '1';
                    h_frame_strobe <= '1';
                elsif cycle_count = 11185 then
                    q_frame_strobe <= '1';
                elsif cycle_count >= 18640 then
                    q_frame_strobe <= '1';
                    h_frame_strobe <= '1';
                    cycle_count <= X"0000";
                end if;
            end if;
        end if;

        if wr_en = '1' and addr_in = "10111" then
            mode <= data_in(7);

            cycle_count <= X"0000";
            
            if data_in(7) = '1' then
                q_frame_strobe <= '1';
                h_frame_strobe <= '1';
            end if;
        end if;
    end if;
end process;

end architecture arch;
