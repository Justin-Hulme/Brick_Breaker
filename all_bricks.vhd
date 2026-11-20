library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity all_bricks is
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
            active_region : in std_logic;
            frame_done : in std_logic;
            -- hit_vertical : out std_logic;
            -- hit_horizontal : out std_logic;
            is_brick : out std_logic;
            is_mortar : out std_logic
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
        if (row mod 2 = 0) and (col = 40) then
            blank_brick := '1';
        else
            blank_brick := '0';
        end if;
        return blank_brick;
    end function;

    signal is_brick_vec : unsigned(1229 downto 0);
    signal is_mortar_vec : unsigned(1229 downto 0);
begin
    is_brick <= '1' when is_brick_vec > 0 else '0';
    is_mortar <= '1' when is_mortar_vec > 0 else '0';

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
                    active_region => active_region,
                    frame_done => frame_done,
                    -- hit_vertical => hit_vertical,
                    -- hit_horizontal => hit_horizontal,
                    is_brick => is_brick_vec(row*41 + col),
                    is_mortar => is_mortar_vec(row*41 + col)
                );
        end generate brick_col_gen;
    end generate brick_row_gen;
end architecture ; -- gen