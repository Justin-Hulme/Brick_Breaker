library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sfx is
    port (
        clk_25 : in std_logic;
        rst_l : in std_logic;
        sound_selection : in unsigned(1 downto 0);
        sound_trigger : in std_logic;
        sfx_out : out signed(15 downto 0)
    ) ;
end sfx ;

architecture arch of sfx is
    component dynamic_counter is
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
    end component dynamic_counter ;

    constant C4 : natural := 96088/2;
    constant G4 : natural := 64222/2;
    constant E4 : natural := 76288/2;
    constant A3 : natural := 114432/2;
    constant E3 : natural := 152576/2;
    constant B2 : natural := 204675/2;

    constant FIRST_NOTE_LENGTH : natural := 8307739/4;
    constant SECOND_NOTE_LENGTH : natural := 16615478/4;

    type state_t is (IDLE, FIRST_NOTE, SECOND_NOTE);
    signal current_state, next_state : state_t;

    signal note_freq_counter_clear, next_note_freq_counter_clear : std_logic;
    signal note_freq_counter_count_to, next_note_freq_counter_count_to : natural range 0 to 204675;
    signal note_freq_counter_count_en, next_note_freq_counter_count_en : std_logic;
    signal note_freq_counter_count_hit : std_logic;
    signal note_freq_counter_count : natural range 0 to 204675;
    
    signal note_length_counter_clear, next_note_length_counter_clear : std_logic;
    signal note_length_counter_count_to, next_note_length_counter_count_to : natural range 0 to 25174966;
    signal note_length_counter_count_en, next_note_length_counter_count_en : std_logic;
    signal note_length_counter_count_hit : std_logic;

    signal sfx_internal : signed(15 downto 0) := (others => '0');
begin
    sfx_out <= sfx_internal;

    u_note_freq_counter: dynamic_counter
        generic map (
            MAX_COUNT => 204675
        )
        port map (
            clk => clk_25,
            rst_l => rst_l,
            clear => note_freq_counter_clear,
            count_to => note_freq_counter_count_to,
            count_en => note_freq_counter_count_en,
            count_hit => note_freq_counter_count_hit,
            count => note_freq_counter_count 
        );

    process (clk_25)
    begin
        if rising_edge(clk_25) then
            if note_freq_counter_count_hit = '1' then
                if sfx_internal = 0 then
                    sfx_internal <= to_signed(16000, 16);
                else
                    sfx_internal <= -sfx_internal;
                end if;
            elsif note_freq_counter_count = 0 then
                sfx_internal <= (others => '0');
            end if;
        end if;
    end process;

    u_note_length_counter: dynamic_counter
        generic map(
            MAX_COUNT => 25174966
        )
        port map(
            clk => clk_25,
            rst_l => rst_l,
            clear => note_length_counter_clear,
            count_to => note_length_counter_count_to,
            count_en => note_length_counter_count_en,
            count_hit => note_length_counter_count_hit,
            count => open 
        );

    note_picker_fsm_clocked: process(clk_25) 
    begin
        if rising_edge(clk_25) then
            if rst_l = '0' then
                current_state    <= IDLE;
                note_freq_counter_clear <= '0';
                note_freq_counter_count_to <= 0;
                note_freq_counter_count_en <= '0';
                note_length_counter_clear <= '0';
                note_length_counter_count_to <= 0;
                note_length_counter_count_en <= '0';
            else
                current_state    <= next_state;
                note_freq_counter_clear <= next_note_freq_counter_clear;
                note_freq_counter_count_to <= next_note_freq_counter_count_to;
                note_freq_counter_count_en <= next_note_freq_counter_count_en;
                note_length_counter_clear <= next_note_length_counter_clear;
                note_length_counter_count_to <= next_note_length_counter_count_to;
                note_length_counter_count_en <= next_note_length_counter_count_en;
            end if;
        end if;
    end process;

    note_picker_fsm_combinational: process(
        sound_selection, sound_trigger, current_state, 
        note_freq_counter_clear, note_freq_counter_count_to, note_freq_counter_count_en, 
        note_length_counter_clear, note_length_counter_count_to, note_length_counter_count_en, note_length_counter_count_hit
    )
    begin
        case current_state is
        when IDLE =>
            if sound_trigger = '1' then
                next_state <= FIRST_NOTE;

                next_note_freq_counter_clear <= '1';
                next_note_length_counter_clear <= '1';
                
                next_note_freq_counter_count_en <= '1';
                next_note_length_counter_count_en <= '1';
                
                next_note_length_counter_count_to <= FIRST_NOTE_LENGTH;

                case sound_selection is
                    when "00" => next_note_freq_counter_count_to <= C4;
                    when "01" => next_note_freq_counter_count_to <= E4;
                    when "10" => next_note_freq_counter_count_to <= A3;
                    when "11" => next_note_freq_counter_count_to <= E3;
                    when others => next_note_freq_counter_count_to <= C4;
                end case;
            else 
                next_state <= IDLE;

                next_note_freq_counter_clear <= '1';
                next_note_length_counter_clear <= '1';
                
                next_note_freq_counter_count_en <= '0';
                next_note_length_counter_count_en <= '0';
                
                next_note_freq_counter_count_to <= 0;
                next_note_length_counter_count_to <= 0;
            end if;
        when FIRST_NOTE =>
            if sound_trigger = '1' then
                next_state <= FIRST_NOTE;

                next_note_freq_counter_clear <= '1';
                next_note_length_counter_clear <= '1';
                
                next_note_freq_counter_count_en <= '1';
                next_note_length_counter_count_en <= '1';
                
                next_note_length_counter_count_to <= FIRST_NOTE_LENGTH;

                case sound_selection is
                    when "00" => next_note_freq_counter_count_to <= C4;
                    when "01" => next_note_freq_counter_count_to <= E4;
                    when "10" => next_note_freq_counter_count_to <= A3;
                    when "11" => next_note_freq_counter_count_to <= E3;
                    when others => next_note_freq_counter_count_to <= C4;
                end case;
            elsif note_length_counter_count_hit = '1' then
                next_state <= SECOND_NOTE;

                next_note_length_counter_clear <= '1';
                
                next_note_freq_counter_count_en <= '1';
                next_note_length_counter_count_en <= '1';
                
                next_note_length_counter_count_to <= SECOND_NOTE_LENGTH;

                case sound_selection is
                    when "00" => 
                        next_note_freq_counter_count_to <= G4;
                        next_note_freq_counter_clear <= '1';
                    when "01" => 
                        next_note_freq_counter_count_to <= E4;
                        next_note_freq_counter_clear <= '0';
                    when "10" => 
                        next_note_freq_counter_count_to <= A3;
                        next_note_freq_counter_clear <= '0';
                    when "11" => 
                        next_note_freq_counter_count_to <= B2;
                        next_note_freq_counter_clear <= '1';
                    when others => next_note_freq_counter_count_to <= C4;
                end case;
            else 
                next_state <= FIRST_NOTE;

                next_note_freq_counter_clear <= '0';
                next_note_length_counter_clear <= '0';
                
                next_note_freq_counter_count_en <= '1';
                next_note_length_counter_count_en <= '1';
                
                next_note_freq_counter_count_to <= note_freq_counter_count_to;
                next_note_length_counter_count_to <= note_length_counter_count_to;
            end if;
        when SECOND_NOTE =>
            if sound_trigger = '1' then
                next_state <= FIRST_NOTE;

                next_note_freq_counter_clear <= '1';
                next_note_length_counter_clear <= '1';
                
                next_note_freq_counter_count_en <= '1';
                next_note_length_counter_count_en <= '1';
                
                next_note_length_counter_count_to <= FIRST_NOTE_LENGTH;

                case sound_selection is
                    when "00" => next_note_freq_counter_count_to <= C4;
                    when "01" => next_note_freq_counter_count_to <= E4;
                    when "10" => next_note_freq_counter_count_to <= A3;
                    when "11" => next_note_freq_counter_count_to <= E3;
                    when others => next_note_freq_counter_count_to <= C4;
                end case;
            elsif note_length_counter_count_hit = '1' then
                next_state <= IDLE;
                
                next_note_freq_counter_clear <= '1';
                next_note_length_counter_clear <= '1';
                
                next_note_freq_counter_count_en <= '0';
                next_note_length_counter_count_en <= '0';
                
                next_note_freq_counter_count_to <= 0;
                next_note_length_counter_count_to <= 0;
            else 
                next_state <= SECOND_NOTE;
                
                next_note_freq_counter_clear <= '0';
                next_note_length_counter_clear <= '0';
                
                next_note_freq_counter_count_en <= '1';
                next_note_length_counter_count_en <= '1';
                
                next_note_freq_counter_count_to <= note_freq_counter_count_to;
                next_note_length_counter_count_to <= note_length_counter_count_to;
            end if;
        end case;
    end process;

end architecture ; -- arch