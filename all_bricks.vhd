library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity all_bricks is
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
		score_1 : out natural range 0 to 9;
        score_10 : out natural range 0 to 9;
        score_100 : out natural range 0 to 9;
        score_1000 : out natural range 0 to 9
    ) ;
end entity all_bricks ;

architecture gen of all_bricks is
    component brick
        generic(
            x_pos : signed(11 downto 0);
            y_pos : signed(11 downto 0);
            blank_brick : std_logic
        );
        port (
            clk : in std_logic;
            reset_l : in std_logic;
            x_in : in signed(11 downto 0);
            y_in : in signed(11 downto 0);
            ball_pos_x : in unsigned(10 downto 0);
            ball_pos_y : in unsigned(10 downto 0);
            last_ball_pos_x : in unsigned(10 downto 0);
            last_ball_pos_y : in unsigned(10 downto 0);
            active_region : in std_logic;
            frame_done : in std_logic;
            hit_vertical : out std_logic;
            hit_horizontal : out std_logic;
            is_brick : out std_logic;
            is_mortar : out std_logic;
            is_brick_gone : out std_logic
        ) ;
    end component brick ;

    constant total_brick_width : integer := 16;
    constant total_brick_height : integer := 8;

    -- function to handle offset of even row bricks
    function calc_x_pos(row : integer; col : integer) return signed is
        variable x : integer;
    begin
        if (row mod 2 = 0) then
            x := col * total_brick_width - (total_brick_width/2);
        else
            x := col * total_brick_width;
        end if;
        return to_signed(x, 12);
    end function;

    -- function to handle bricks off the side of the screen
    function calc_blank_brick(row : integer; col : integer) return std_logic is
        variable blank_brick : std_logic;
    begin
        if (row mod 2 = 1) and (col = 40) then
            blank_brick := '1';
        else
            blank_brick := '0';
        end if;
        return blank_brick;
    end function;

    signal is_brick_vec : unsigned(1229 downto 0);
    signal is_mortar_vec : unsigned(1229 downto 0);
    signal hit_vertical_vec : unsigned(1229 downto 0);
    signal hit_horizontal_vec : unsigned(1229 downto 0);
    signal is_gone_vec : unsigned(1229 downto 0);

    signal last_ball_pos_x : unsigned(10 downto 0);
    signal last_ball_pos_y : unsigned(10 downto 0);

    signal hit_vertical_internal : std_logic;
    signal hit_horizontal_internal : std_logic;
begin
    is_brick <= '1' when is_brick_vec > 0 else '0';
    is_mortar <= '1' when is_mortar_vec > 0 else '0';
    hit_vertical_internal <= '1' when hit_vertical_vec > 0 else '0';
    hit_horizontal_internal <= '1' when hit_horizontal_vec > 0 else '0';
    hit_vertical <= hit_vertical_internal;
    hit_horizontal <= hit_horizontal_internal;

    process(clk, reset_l)
     variable score_1_var    : natural range 0 to 9;
     variable score_10_var   : natural range 0 to 9;
     variable score_100_var  : natural range 0 to 9;
     variable score_1000_var : natural range 0 to 9;
     variable scan_idx       : natural range 0 to 1229;
     variable scanning       : std_logic;
 begin
     if reset_l = '0' then
         score_1_var    := 0;
         score_10_var   := 0;
         score_100_var  := 0;
         score_1000_var := 0;
         scan_idx       := 0;
         scanning       := '0';
         score_1        <= 0;
         score_10       <= 0;
         score_100      <= 0;
         score_1000     <= 0;
     elsif rising_edge(clk) then
         if frame_done = '1' then
             score_1_var    := 0;
             score_10_var   := 0;
             score_100_var  := 0;
             score_1000_var := 0;
             scan_idx       := 0;
             scanning       := '1';
         elsif scanning = '1' then
             if is_gone_vec(scan_idx) = '1' then
                 if score_1_var = 9 then
                     score_1_var := 0;
                     if score_10_var = 9 then
                         score_10_var := 0;
                         if score_100_var = 9 then
                             score_100_var  := 0;
                             score_1000_var := score_1000_var + 1;
                         else
                             score_100_var := score_100_var + 1;
                         end if;
                     else
                         score_10_var := score_10_var + 1;
                     end if;
                 else
                     score_1_var := score_1_var + 1;
                 end if;
             end if;

             if scan_idx = 1229 then
                 score_1    <= score_1_var;
                 score_10   <= score_10_var;
                 score_100  <= score_100_var;
                 score_1000 <= score_1000_var;
                 scanning   := '0';
             else
                 scan_idx := scan_idx + 1;
             end if;
         end if;
     end if;
 end process;

    process(clk, reset_l)
    begin
        if reset_l = '0' then
            last_ball_pos_x <= (others => '0');
            last_ball_pos_y <= (others => '0');
        elsif rising_edge(clk) then
            if frame_done = '1' then
                last_ball_pos_x <= ball_pos_x;
                last_ball_pos_y <= ball_pos_y;
            end if;
        end if;
    end process;

    brick_row_gen : for row in 0 to 29 generate
        brick_col_gen : for col in 0 to 40 generate
            u_inst : brick
                generic map (
                    x_pos => calc_x_pos(row, col),
                    y_pos => to_signed(row * total_brick_height, 12),
                    blank_brick => calc_blank_brick(row, col)
                )
                port map(
                    clk => clk,
                    reset_l => reset_l,
                    x_in => '0' & signed(x_in),
                    y_in => '0' & signed(y_in),
                    ball_pos_x => ball_pos_x,
                    ball_pos_y => ball_pos_y,
                    last_ball_pos_x => last_ball_pos_x,
                    last_ball_pos_y => last_ball_pos_y,
                    active_region => active_region,
                    frame_done => frame_done,
                    hit_vertical => hit_vertical_vec(row*41 + col),
                    hit_horizontal => hit_horizontal_vec(row*41 + col),
                    is_brick => is_brick_vec(row*41 + col),
                    is_mortar => is_mortar_vec(row*41 + col),
                    is_brick_gone => is_gone_vec(row*41 + col)
                );
        end generate brick_col_gen;
    end generate brick_row_gen;
end architecture ; -- gen