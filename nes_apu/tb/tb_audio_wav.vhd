library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity tb_audio_wav is
end entity tb_audio_wav;

architecture sim of tb_audio_wav is

    constant CLK_PERIOD        : time    := 39722 ps; -- ~25.174966 MHz
    constant SAMPLE_RATE_HZ    : integer := 49170;
    constant SECONDS_TO_RENDER : real    := 5.0;
    constant TOTAL_SAMPLES     : integer := integer(SECONDS_TO_RENDER * real(SAMPLE_RATE_HZ));

    signal clk            : std_logic := '0';
    signal rst_l          : std_logic := '0';
    signal i2s_clk_en     : std_logic;
    signal nes_cpu_clk_en : std_logic;
    signal addr           : unsigned(4 downto 0);
    signal data           : std_logic_vector(7 downto 0);
    signal wr_en          : std_logic;
    signal sample         : signed(15 downto 0);
    signal bck            : std_logic;
    signal lck            : std_logic;
    signal dout           : std_logic;
    signal sim_done       : boolean := false;

begin

    u_clk_en: entity work.clk_en_gen
        port map (
            clk        => clk,
            rst_l      => rst_l,
            i2s_clk_en => i2s_clk_en,
            apu_clk_en => nes_cpu_clk_en
        );

    u_loader: entity work.loader
        port map (
            clk      => clk,
            rst_l    => rst_l,
            addr_out => addr,
            data_out => data,
            wr_en    => wr_en
        );

    u_nes_apu: entity work.nes_apu
        port map (
            clk            => clk,
            rst_l          => rst_l,
            nes_cpu_clk_en => nes_cpu_clk_en,
            addr_in        => addr,
            data_in        => data,
            wr_en          => wr_en,
            pulse1_sw      => '1',
            pulse2_sw      => '1',
            triangle_sw    => '1',
            noise_sw       => '1',
            music_vol      => "111",
            sample_out     => sample
        );

    u_i2s_driver: entity work.i2s_driver
        port map (
            clk    => clk,
            rst_l  => rst_l,
            clk_en => i2s_clk_en,
            sample => std_logic_vector(sample),
            bck    => bck,
            lck    => lck,
            dout   => dout
        );

    clk <= not clk after CLK_PERIOD / 2 when not sim_done else '0';

    capture_proc: process
        file audio_file  : text open write_mode is "vhdl_audio_dump.txt";
        variable line_v  : line;
        variable word_v  : std_logic_vector(15 downto 0);
        variable pcm_val : integer;
    begin
        rst_l <= '0';
        for i in 1 to 10 loop
            wait until rising_edge(clk);
        end loop;
        rst_l <= '1';

        report "Starting VHDL audio capture (" & integer'image(TOTAL_SAMPLES) & " samples @ " & integer'image(SAMPLE_RATE_HZ) & " Hz)..." severity note;

        for s in 1 to TOTAL_SAMPLES loop
            wait until falling_edge(lck);
            wait until rising_edge(bck); -- Skip Philips I2S 1-BCK dummy bit

            for b in 15 downto 0 loop
                wait until rising_edge(bck);
                word_v(b) := dout;
            end loop;

            pcm_val := to_integer(signed(word_v));
            write(line_v, pcm_val);
            writeline(audio_file, line_v);

            if (s mod (SAMPLE_RATE_HZ / 2)) = 0 then
                report "Captured " & integer'image(s) & " / " & integer'image(TOTAL_SAMPLES) & " samples..." severity note;
            end if;
        end loop;

        file_close(audio_file);
        report "DONE: Audio dump written to vhdl_audio_dump.txt (" & integer'image(TOTAL_SAMPLES) & " samples)." severity note;
        sim_done <= true;
        wait;
    end process capture_proc;

end architecture sim;
