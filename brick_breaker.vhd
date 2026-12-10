library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity brick_breaker is
    port(
        clk : in std_logic;
        rst_l : in std_logic;
        ball_drop_l : in std_logic;
        hex : out std_logic_vector(8*6-1 downto 0);
        VGA_R : out std_logic_vector(3 downto 0);
        VGA_G : out std_logic_vector(3 downto 0);
        VGA_B : out std_logic_vector(3 downto 0);
        VGA_HS : out std_logic;
        VGA_VS : out std_logic;
        leds      : out std_logic_vector(9 downto 0);
        switches  : in  std_logic_vector(9 downto 0);
        GSENSOR_CS_N : out std_logic;
        GSENSOR_SCLK : out std_logic;
        GSENSOR_SDI  : out std_logic;
        GSENSOR_SDO  : in std_logic;
        bck          : out std_logic;
        lck          : out std_logic;
        dout         : out std_logic
    );
end entity brick_breaker;

architecture top of brick_breaker is
    component vga_timing
        port(
            clk : in std_logic;
            x_out : out unsigned(10 downto 0);
            y_out : out unsigned(10 downto 0);
            hsync : out std_logic;
            vsync : out std_logic;
            active_region : out std_logic;
            frame_done : out std_logic
        );
    end component vga_timing;

    component pll
		port
		(
			areset	: in std_logic  := '0';
			inclk0	: in std_logic  := '0';
			c0		: out std_logic ;
			locked	: out std_logic 
		);
	end component pll;

    component segment_decoder
        port (
            num_in : in natural range 0 to 15;
            decimal_in : in std_logic;
            seg_out : out std_logic_vector (7 downto 0)
        );
    end component segment_decoder;

    component counter
		generic (
			COUNT_TO : integer := 0
		);
	
		port (
			clk : in std_logic;
			rst_l : in std_logic;
			
			count_en : in std_logic;			-- incoming to count module
			count_hit : out std_logic;			-- outgoing from count module
			count : out natural range 0 to COUNT_TO
		);
	end component counter;

    component all_bricks is
        port (
            clk : in std_logic;
            reset_l : in std_logic;
            x_in : in unsigned(10 downto 0);
            y_in : in unsigned(10 downto 0);
            ball_pos_x : in unsigned(10 downto 0);
            ball_pos_y : in unsigned(10 downto 0);
            active_region : in std_logic;
            frame_done : in std_logic;
            hit_vertical : out std_logic;
            hit_horizontal : out std_logic;
            is_brick : out std_logic;
            is_mortar : out std_logic;
			bricks_hit : out natural range 0 to 4;
            bricks_hit_trigger : out std_logic
        ) ;
    end component all_bricks ;

    component paddle is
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
    end component paddle ;

    component accelerometer is
        port (
            clk : in std_logic;
            rst_l : in std_logic;
            frame_done : in std_logic;
            GSENSOR_CS_N : out std_logic;
            GSENSOR_SCLK : out std_logic;
            GSENSOR_SDI  : out std_logic;
            GSENSOR_SDO  : in std_logic;
            paddle_pos : out unsigned(9 downto 0)
        );
    end component accelerometer ;

    component ball is
        port (
            clk_25 : in std_logic;
            rst_l : in std_logic;
            active_region : in std_logic;
            frame_done : in std_logic;
            request_ball : in std_logic;
            x_in : in unsigned(10 downto 0);
            y_in : in unsigned(10 downto 0);
            hit_vertical : in std_logic;
            hit_horizontal : in std_logic;
            paddle_hit_region : in std_logic_vector(5 downto 0);
            ball_pos_x : out unsigned(10 downto 0);
            ball_pos_y : out unsigned(10 downto 0);
            is_ball : out std_logic;
            balls_remaining : out std_logic_vector(4 downto 0);
            sound_selection : out unsigned(1 downto 0);
            sound_trigger : out std_logic
        );
    end component ball ;

    component clk_en_gen is
        port (
            clk        : in  std_logic;
            rst_l      : in  std_logic;
            i2s_clk_en : out std_logic;
            apu_clk_en : out std_logic
        );
    end component clk_en_gen;

    component i2s_driver is
        port (
            clk    : in  std_logic;
            rst_l  : in  std_logic;
            clk_en : in  std_logic;
            sample : in  std_logic_vector(15 downto 0);
            bck    : out std_logic;
            lck    : out std_logic;
            dout   : out std_logic
        );
    end component i2s_driver;

    component loader is
        port (
            clk      : in  std_logic;
            rst_l    : in  std_logic;
            addr_out : out unsigned(4 downto 0);
            data_out : out std_logic_vector(7 downto 0);
            wr_en    : out std_logic
        );
    end component loader;

    component nes_apu is
        port (
            clk            : in  std_logic;
            rst_l          : in  std_logic;
            nes_cpu_clk_en : in  std_logic;
            addr_in        : in  unsigned(4 downto 0);
            data_in        : in  std_logic_vector(7 downto 0);
            wr_en          : in  std_logic;
            pulse1_sw      : in  std_logic;
            pulse2_sw      : in  std_logic;
            triangle_sw    : in  std_logic;
            noise_sw       : in  std_logic;
            music_vol      : in  unsigned(2 downto 0);
            sfx_vol        : in  unsigned(2 downto 0);
            sfx_in         : in  signed(15 downto 0);
            sample_out     : out signed(15 downto 0)
        );
    end component nes_apu;

    component sfx is
        port (
            clk_25 : in std_logic;
            rst_l : in std_logic;
            sound_selection : in unsigned(1 downto 0);
            sound_trigger : in std_logic;
            sfx_out : out signed(15 downto 0)
        ) ;
    end component sfx ;

    signal clk_25 : std_logic;
    signal locked : std_logic;

    signal x : unsigned(10 downto 0);
    signal y : unsigned(10 downto 0);
    signal active_region : std_logic;
    signal frame_done : std_logic;
	 
    signal pixel_r_reg : std_logic_vector(3 downto 0);
    signal pixel_g_reg : std_logic_vector(3 downto 0);
    signal pixel_b_reg : std_logic_vector(3 downto 0);
    signal hsync_reg : std_logic;
    signal vsync_reg : std_logic;

    signal count_enable_vec : std_logic_vector(4 downto 0);
    subtype COUNT_T is natural range 0 to 10;
    type COUNT_ARRAY_T is array (0 to 3) of COUNT_T;

    signal count_array : COUNT_ARRAY_T;
    
    signal is_brick : std_logic;
    signal is_mortar : std_logic;
    signal is_paddle : std_logic;

    signal paddle_pos : unsigned(9 downto 0);

    -- signal seg_val : unsigned(23 downto 0);
    -- signal accel_val : unsigned(15 downto 0);

    signal paddle_hit_region : std_logic_vector(5 downto 0);
    signal ball_pos_x : unsigned(10 downto 0);
    signal ball_pos_y : unsigned(10 downto 0);
    signal is_ball : std_logic;
    signal balls_remaining : std_logic_vector(4 downto 0);

    signal hit_vertical : std_logic;
    signal hit_horizontal : std_logic;

    signal i2s_clk_en     : std_logic;
    signal nes_cpu_clk_en : std_logic;
    signal apu_sample     : signed(15 downto 0);
    signal i2s_sample     : std_logic_vector(15 downto 0);
    signal apu_addr       : unsigned(4 downto 0);
    signal apu_data       : std_logic_vector(7 downto 0);
    signal apu_wr_en      : std_logic;

    signal sound_selection : unsigned(1 downto 0);
    signal sound_trigger : std_logic;
    signal sfx_signal : signed(15 downto 0);

    signal bricks_hit : natural range 0 to 4;
    signal bricks_hit_trigger : std_logic;
begin
    leds(4 downto 0) <= balls_remaining;
    leds(9 downto 5) <= (others => '0');
    -- paddle_pos <= switches;

    -- seg_val(9 downto 0) <= paddle_pos;
    -- seg_val(23 downto 10) <= (others => '0');

    u_pll : pll
		port map(
			areset => not rst_l,
			inclk0 => clk,
			c0 => clk_25,
			locked => locked
		);

    u_vga_timing : vga_timing
        port map(
            clk => clk_25,
            x_out => x,
            y_out => y,
            hsync => hsync_reg,
            vsync => vsync_reg,
            active_region => active_region,
            frame_done => frame_done
        );

    score_gen : for i in 2 to 5 generate
        u_counter_inst : counter
            generic map (
                COUNT_TO => 10
            )
            port map (
                clk => clk_25,
                rst_l => locked,  
                count_en => count_enable_vec(i - 2),		-- incoming to count module
                count_hit => count_enable_vec(i - 1),		-- outgoing from count module
                count => count_array(i-2)
            );

        u_inst : segment_decoder
            port map (
                num_in => count_array(i-2),
                decimal_in => '0',
                seg_out => hex(((8*i)+7) downto (8*i))
            );
    end generate score_gen;

    zero_hex_gen : for i in 0 to 1 generate
        u_inst : segment_decoder
            port map (
                num_in => 0,
                decimal_in => '0',
                seg_out => hex(((8*i)+7) downto (8*i))
            );
    end generate zero_hex_gen;

    -- decoder_gen : for i in 0 to 5 generate
    --     u_inst : entity work.segment_decoder
    --         port map (
    --             num_in => to_integer(seg_val((4*i)+3 downto 4*i)),
    --             decimal_in => '0',
    --             seg_out => hex(((8*i)+7) downto (8*i))
    --         );
    -- end generate;

    u_paddle: paddle
        port map(
            clk => clk_25,
            active_region => active_region,
            center_x_pos => paddle_pos,
            x_in => x,
            y_in => y,
            ball_pos_x => ball_pos_x,
            ball_pos_y => ball_pos_y,
            is_paddle => is_paddle,
            paddle_hit_region => paddle_hit_region
        ) ;

    u_accelerometer: accelerometer
        port map(
            clk => clk_25,
            rst_l => locked,
            frame_done => frame_done,
            GSENSOR_CS_N => GSENSOR_CS_N,
            GSENSOR_SCLK => GSENSOR_SCLK,
            GSENSOR_SDI => GSENSOR_SDI,
            GSENSOR_SDO => GSENSOR_SDO,
            paddle_pos => paddle_pos
        );

    u_ball: ball
        port map (
            clk_25 => clk_25,
            rst_l => locked,
            active_region => active_region,
            frame_done => frame_done,
            request_ball => not ball_drop_l,
            x_in => x,
            y_in => y,
            hit_vertical => hit_vertical,
            hit_horizontal => hit_horizontal,
            paddle_hit_region => paddle_hit_region,
            ball_pos_x => ball_pos_x,
            ball_pos_y => ball_pos_y,
            is_ball => is_ball,
            balls_remaining => balls_remaining,
            sound_selection => sound_selection,
            sound_trigger => sound_trigger
        );

    u_sfx: sfx
        port map (
            clk_25 => clk_25,
            rst_l => locked,
            sound_selection => sound_selection,
            sound_trigger => sound_trigger,
            sfx_out => sfx_signal
        ) ;

    process (is_brick, is_mortar, is_paddle, active_region, is_ball)
    begin
        if active_region = '1' then
            if is_mortar = '1' then
                pixel_r_reg <= X"F";
                pixel_g_reg <= X"F";
                pixel_b_reg <= X"F";
            elsif is_brick = '1' then
                pixel_r_reg <= X"8";
                pixel_g_reg <= X"0";
                pixel_b_reg <= X"0";
            elsif is_paddle = '1' then
                pixel_r_reg <= X"B";
                pixel_g_reg <= X"8";
                pixel_b_reg <= X"5";
            elsif is_ball = '1' then
                pixel_r_reg <= X"F";
                pixel_g_reg <= X"F";
                pixel_b_reg <= X"F";
            else 
                pixel_r_reg <= X"0";
                pixel_g_reg <= X"0";
                pixel_b_reg <= X"0";
            end if;
        else 
            pixel_r_reg <= X"0";
            pixel_g_reg <= X"0";
            pixel_b_reg <= X"0";
        end if;
    end process;

    process (clk_25)
    begin
        if (rising_edge(clk_25)) then
            VGA_R <= pixel_r_reg;
            VGA_G <= pixel_g_reg;
            VGA_B <= pixel_b_reg;
            VGA_HS <= hsync_reg;
            VGA_VS <= vsync_reg;
        end if;
    end process;

    u_all_bricks : all_bricks
        port map (
            clk => clk_25,
            reset_l => locked,
            x_in => x,
            y_in => y,
            ball_pos_x => ball_pos_x,
            ball_pos_y => ball_pos_y,
            active_region => active_region,
            frame_done => frame_done,
            hit_vertical => hit_vertical,
            hit_horizontal => hit_horizontal,
            is_brick => is_brick,
            is_mortar => is_mortar,
            bricks_hit => bricks_hit,
            bricks_hit_trigger => bricks_hit_trigger
        ) ;

    process (clk)
        variable brick_hit_count : natural range 0 to 4 := 0;
    begin
        if rising_edge(clk) then
            count_enable_vec(0) <= '0';

            if bricks_hit_trigger = '1' then
                brick_hit_count := bricks_hit;
            end if;
            
            if brick_hit_count > 0 then
                brick_hit_count := brick_hit_count - 1;
                count_enable_vec(0) <= '1';
            end if;
        end if;
    end process;

    i2s_sample <= std_logic_vector(apu_sample);

    u_clk_en : clk_en_gen
        port map (
            clk        => clk_25,
            rst_l      => locked,
            i2s_clk_en => i2s_clk_en,
            apu_clk_en => nes_cpu_clk_en
        );

    u_i2s_driver : i2s_driver
        port map (
            clk    => clk_25,
            rst_l  => locked,
            clk_en => i2s_clk_en,
            sample => i2s_sample,
            bck    => bck,
            lck    => lck,
            dout   => dout
        );

    u_loader : loader
        port map (
            clk      => clk_25,
            rst_l    => locked,
            addr_out => apu_addr,
            data_out => apu_data,
            wr_en    => apu_wr_en
        );

    u_nes_apu : nes_apu
        port map (
            clk            => clk_25,
            rst_l          => locked,
            nes_cpu_clk_en => nes_cpu_clk_en,
            addr_in        => apu_addr,
            data_in        => apu_data,
            wr_en          => apu_wr_en,
            pulse1_sw      => switches(6),
            pulse2_sw      => switches(7),
            triangle_sw    => switches(8),
            noise_sw       => switches(9),
            music_vol      => unsigned(switches(2 downto 0)),
            sfx_vol        => unsigned(switches(5 downto 3)),
            sfx_in         => sfx_signal,
            sample_out     => apu_sample
        );
end architecture top ;