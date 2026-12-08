library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity nes_apu is
    port (
        clk            : in  std_logic;
        rst_l          : in  std_logic;
        nes_cpu_clk_en : in  std_logic;
        addr_in        : in  unsigned(4 downto 0);
        data_in        : in  std_logic_vector(7 downto 0);
        wr_en          : in  std_logic;
        pulse1_sw : in std_logic;
        pulse2_sw : in std_logic;
        triangle_sw : in std_logic;
        noise_sw : in std_logic;
        music_vol: in unsigned(2 downto 0);
        sfx_vol : in unsigned(2 downto 0);
        sfx_in : in signed(15 downto 0); 
        sample_out     : out signed(15 downto 0) := (others => '0')
    );
end entity nes_apu;

architecture arch of nes_apu is

    component frame_counter is
        port (
            clk            : in  std_logic;
            rst_l          : in  std_logic;
            clk_en         : in  std_logic;
            addr_in        : in  unsigned(4 downto 0);
            data_in        : in  std_logic_vector(7 downto 0);
            wr_en          : in  std_logic;
            q_frame_strobe : out std_logic;
            h_frame_strobe : out std_logic
        );
    end component frame_counter;

    component mixer is
        port (
            clk         : in  std_logic;
            pulse1_in   : in  unsigned(3 downto 0);
            pulse2_in   : in  unsigned(3 downto 0);
            triangle_in : in  unsigned(3 downto 0);
            noise_in    : in  unsigned(3 downto 0);
            sample_out  : out signed(15 downto 0)
        );
    end component mixer;

    component noise is
        port (
            clk            : in  std_logic;
            rst_l          : in  std_logic;
            apu_clk_en     : in  std_logic;
            q_frame_strobe : in  std_logic;
            h_frame_strobe : in  std_logic;
            addr_in        : in  unsigned(4 downto 0);
            data_in        : in  std_logic_vector(7 downto 0);
            wr_en          : in  std_logic;
            chan_enable    : in  std_logic;
            sample_out     : out unsigned(3 downto 0)
        );
    end component noise;

    component pulse is
        generic (
            BASE_ADDR : unsigned(4 downto 0)
        );
        port (
            clk            : in  std_logic;
            rst_l          : in  std_logic;
            apu_clk_en     : in  std_logic;
            q_frame_strobe : in  std_logic;
            h_frame_strobe : in  std_logic;
            addr_in        : in  unsigned(4 downto 0);
            data_in        : in  std_logic_vector(7 downto 0);
            wr_en          : in  std_logic;
            chan_enable    : in  std_logic;
            sample_out     : out unsigned(3 downto 0)
        );
    end component pulse;

    component triangle is
        port (
            clk            : in  std_logic;
            rst_l          : in  std_logic;
            cpu_clk_en     : in  std_logic;
            q_frame_strobe : in  std_logic;
            h_frame_strobe : in  std_logic;
            addr_in        : in  unsigned(4 downto 0);
            data_in        : in  std_logic_vector(7 downto 0);
            wr_en          : in  std_logic;
            chan_enable    : in  std_logic;
            sample_out     : out unsigned(3 downto 0)
        );
    end component triangle;

    signal nes_apu_clk_count : natural range 0 to 1 := 0;
    signal nes_apu_clk_en    : std_logic            := '0';

    signal q_frame_strobe    : std_logic            := '0';
    signal h_frame_strobe    : std_logic            := '0';

    signal pulse1_sample     : unsigned(3 downto 0) := (others => '0');
    signal pulse2_sample     : unsigned(3 downto 0) := (others => '0');
    signal triangle_sample   : unsigned(3 downto 0) := (others => '0');
    signal noise_sample      : unsigned(3 downto 0) := (others => '0');

    signal pulse1_en         : std_logic            := '0';
    signal pulse2_en         : std_logic            := '0';
    signal triangle_en       : std_logic            := '0';
    signal noise_en          : std_logic            := '0';

    signal pulse1_sample_mutable : unsigned(3 downto 0);
    signal pulse2_sample_mutable : unsigned(3 downto 0);
    signal triangle_sample_mutable : unsigned(3 downto 0);
    signal noise_sample_mutable : unsigned(3 downto 0);

    signal mixer_out    : signed(15 downto 0) := (others => '0');
    signal music_scaled : signed(19 downto 0) := (others => '0');
	 signal sfx_scaled : signed(19 downto 0) := (others => '0');
begin
    pulse1_sample_mutable   <= pulse1_sample   when pulse1_sw = '1'   else (others => '0');
    pulse2_sample_mutable   <= pulse2_sample   when pulse2_sw = '1'   else (others => '0');
    triangle_sample_mutable <= triangle_sample when triangle_sw = '1' else (others => '0');
    noise_sample_mutable    <= noise_sample    when noise_sw = '1'    else (others => '0');

    music_scaled <= mixer_out * signed('0' & music_vol);
    sfx_scaled <= sfx_in * signed('0' & sfx_vol);
    sample_out   <= resize(shift_right(music_scaled + sfx_scaled, 3), 16);

    u_frame_counter: frame_counter
        port map (
            clk            => clk,
            rst_l          => rst_l,
            clk_en         => nes_apu_clk_en,
            addr_in        => addr_in,
            data_in        => data_in,
            wr_en          => wr_en,
            q_frame_strobe => q_frame_strobe,
            h_frame_strobe => h_frame_strobe
        );

    u_mixer: mixer
        port map (
            clk         => clk,
            pulse1_in   => pulse1_sample_mutable,
            pulse2_in   => pulse2_sample_mutable,
            triangle_in => triangle_sample_mutable,
            noise_in    => noise_sample_mutable,
            sample_out  => mixer_out
        );

    u_noise: noise
        port map (
            clk            => clk,
            rst_l          => rst_l,
            apu_clk_en     => nes_apu_clk_en,
            q_frame_strobe => q_frame_strobe,
            h_frame_strobe => h_frame_strobe,
            addr_in        => addr_in,
            data_in        => data_in,
            wr_en          => wr_en,
            chan_enable    => noise_en,
            sample_out     => noise_sample
        );

    u_pulse1: pulse
        generic map (
            BASE_ADDR => "00000"
        )
        port map (
            clk            => clk,
            rst_l          => rst_l,
            apu_clk_en     => nes_apu_clk_en,
            q_frame_strobe => q_frame_strobe,
            h_frame_strobe => h_frame_strobe,
            addr_in        => addr_in,
            data_in        => data_in,
            wr_en          => wr_en,
            chan_enable    => pulse1_en,
            sample_out     => pulse1_sample
        );

    u_pulse2: pulse
        generic map (
            BASE_ADDR => "00100"
        )
        port map (
            clk            => clk,
            rst_l          => rst_l,
            apu_clk_en     => nes_apu_clk_en,
            q_frame_strobe => q_frame_strobe,
            h_frame_strobe => h_frame_strobe,
            addr_in        => addr_in,
            data_in        => data_in,
            wr_en          => wr_en,
            chan_enable    => pulse2_en,
            sample_out     => pulse2_sample
        );

    u_triangle: triangle 
        port map (
            clk            => clk,
            rst_l          => rst_l,
            cpu_clk_en     => nes_cpu_clk_en,
            q_frame_strobe => q_frame_strobe,
            h_frame_strobe => h_frame_strobe,
            addr_in        => addr_in,
            data_in        => data_in,
            wr_en          => wr_en,
            chan_enable    => triangle_en,
            sample_out     => triangle_sample
        );

    apu_clk_en: process(clk)
    begin
        if rising_edge(clk) then
            if rst_l = '0' then
                nes_apu_clk_count <= 0;
                nes_apu_clk_en    <= '0';
            else
                nes_apu_clk_en <= '0';

                if nes_cpu_clk_en = '1' then
                    if nes_apu_clk_count < 1 then
                        nes_apu_clk_count <= nes_apu_clk_count + 1;
                    else
                        nes_apu_clk_count <= 0;
                        nes_apu_clk_en    <= '1';
                    end if;
                end if;
            end if;
        end if;
    end process apu_clk_en;

    master_control: process(clk)
    begin
        if rising_edge(clk) then
            if rst_l = '0' then
                pulse1_en   <= '0';
                pulse2_en   <= '0';
                triangle_en <= '0';
                noise_en    <= '0';
            else
                if addr_in = "10101" and wr_en = '1' then
                    pulse1_en   <= data_in(0);
                    pulse2_en   <= data_in(1);
                    triangle_en <= data_in(2);
                    noise_en    <= data_in(3);
                end if;
            end if;
        end if;
    end process master_control;

end architecture arch;
