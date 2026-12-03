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
        GSENSOR_SDO  : in std_logic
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
            active_region : in std_logic;
            frame_done : in std_logic;
            -- hit_vertical : out std_logic;
            -- hit_horizontal : out std_logic;
            is_brick : out std_logic;
            is_mortar : out std_logic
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
            paddle_hit_region : out std_logic_vector(4 downto 0)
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
            vert_hit : in std_logic;
            horz_hit : in std_logic;
            paddle_hit_region : in std_logic_vector(4 downto 0);
            ball_pos_x : out unsigned(10 downto 0);
            ball_pos_y : out unsigned(10 downto 0);
            is_ball : out std_logic;
            balls_remaining : out std_logic_vector(4 downto 0)
        );
    end component ball ;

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

    signal seg_val : unsigned(23 downto 0);
    -- signal accel_val : unsigned(15 downto 0);

    signal paddle_hit_region : std_logic_vector(4 downto 0);
    signal ball_pos_x : unsigned(10 downto 0);
    signal ball_pos_y : unsigned(10 downto 0);
    signal is_ball : std_logic;
    signal balls_remaining : std_logic_vector(4 downto 0);
begin
    leds(4 downto 0) <= balls_remaining;
    leds(9 downto 5) <= (others => '0');
    -- paddle_pos <= switches;

    seg_val(9 downto 0) <= paddle_pos;
    seg_val(23 downto 10) <= (others => '0');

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
    
    count_enable_vec(0) <= not ball_drop_l;

    -- score_gen : for i in 2 to 5 generate
    --     u_counter_inst : counter
    --         generic map (
    --             COUNT_TO => 10
    --         )
    --         port map (
    --             clk => clk_25,
    --             rst_l => locked,  
    --             count_en => count_enable_vec(i - 2),		-- incoming to count module
    --             count_hit => count_enable_vec(i - 1),		-- outgoing from count module
    --             count => count_array(i-2)
    --         );

    --     u_inst : segment_decoder
    --         port map (
    --             num_in => count_array(i-2),
    --             decimal_in => '0',
    --             seg_out => hex(((8*i)+7) downto (8*i))
    --         );
    -- end generate score_gen;

    -- zero_hex_gen : for i in 0 to 1 generate
    --     u_inst : segment_decoder
    --         port map (
    --             num_in => 0,
    --             decimal_in => '0',
    --             seg_out => hex(((8*i)+7) downto (8*i))
    --         );
    -- end generate zero_hex_gen;

    decoder_gen : for i in 0 to 5 generate
        u_inst : entity work.segment_decoder
            port map (
                num_in => to_integer(seg_val((4*i)+3 downto 4*i)),
                decimal_in => '0',
                seg_out => hex(((8*i)+7) downto (8*i))
            );
    end generate;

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
            vert_hit => '0', -- TODO when bricks are done
            horz_hit => '0', -- TODO when bricks are done
            paddle_hit_region => paddle_hit_region,
            ball_pos_x => ball_pos_x,
            ball_pos_y => ball_pos_y,
            is_ball => is_ball,
            balls_remaining => balls_remaining
        );

    process (is_brick, is_mortar, is_paddle, active_region)
    begin
        if active_region = '1' then
            if is_brick = '1' then
                pixel_r_reg <= X"B";
                pixel_g_reg <= X"5";
                pixel_b_reg <= X"4";
            elsif is_mortar = '1' then
                pixel_r_reg <= X"F";
                pixel_g_reg <= X"F";
                pixel_b_reg <= X"F";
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
            active_region => active_region,
            frame_done => frame_done,
            -- hit_vertical => ,
            -- hit_horizontal => ,
            is_brick => is_brick,
            is_mortar => is_mortar 
        ) ;
end architecture top ;