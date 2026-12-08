library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use ieee.math_real.all;

entity mixer is
    port (
        clk         : in  std_logic;
        pulse1_in   : in  unsigned(3 downto 0);
        pulse2_in   : in  unsigned(3 downto 0);
        triangle_in : in  unsigned(3 downto 0);
        noise_in    : in  unsigned(3 downto 0);
        sample_out  : out signed(15 downto 0) := (others => '0')
    );
end entity mixer;

architecture arch of mixer is
    type pulse_rom_t is array (0 to 30) of unsigned(15 downto 0);

    function init_pulse_rom return pulse_rom_t is
        variable temp : pulse_rom_t;
    begin
        temp(0) := (others => '0');
        for i in 1 to 30 loop
            temp(i) := to_unsigned(integer(round((95.88 / ((8128.0 / real(i)) + 100.0)) * 32767.0)), 16);
        end loop;
        return temp;
    end function init_pulse_rom;

    constant pulse_rom : pulse_rom_t := init_pulse_rom;

    type triangle_noise_rom_t is array (0 to 255) of unsigned(15 downto 0);

    function init_triangle_noise_rom return triangle_noise_rom_t is
        variable temp : triangle_noise_rom_t;
        variable idx : natural range 0 to 255;
        variable t_sum : real;
        variable val : real;
    begin
        for triangle in 0 to 15 loop
            for noise in 0 to 15 loop
                idx := triangle * 16 + noise;
                t_sum := (real(triangle) / 8227.0) + (real(noise) / 12241.0);

                if t_sum > 0.0 then
                    val := 159.79 / ((1.0 / t_sum) + 100.0);
                else
                    val := 0.0;
                end if;

                temp(idx) := to_unsigned(integer(round(val * 32767.0)), 16);
            end loop;
        end loop;   
        return temp;
    end function init_triangle_noise_rom;

    constant triangle_noise_rom : triangle_noise_rom_t := init_triangle_noise_rom;

    signal pulse_sum          : natural range 0 to 30  := 0;
    signal pulse_out          : unsigned(15 downto 0)  := (others => '0');

    signal triangle_noise     : natural range 0 to 255 := 0;
    signal triangle_noise_out : unsigned(15 downto 0)  := (others => '0');

    signal mixed              : unsigned(15 downto 0)  := (others => '0');

    -- 9-bit counter to step filter at 49.17 kHz (25.175 MHz / 512)
    signal sample_cnt : unsigned(8 downto 0) := (others => '0');
    signal x_prev     : signed(16 downto 0)  := (others => '0');
    signal y_state    : signed(25 downto 0)  := (others => '0'); -- Q17.9 fixed-point
begin
    pulse_sum <= to_integer(('0' & pulse1_in) + ('0' & pulse2_in));
    pulse_out <= pulse_rom(pulse_sum);

    triangle_noise <= to_integer(triangle_in & noise_in);
    triangle_noise_out <= triangle_noise_rom(triangle_noise);

    mixed <= pulse_out + triangle_noise_out;

    hpf_proc: process(clk)
        variable x_curr : signed(16 downto 0);
        variable diff   : signed(25 downto 0);
        variable sum    : signed(25 downto 0);
    begin
        if rising_edge(clk) then
            sample_cnt <= sample_cnt + 1;

            if sample_cnt = 511 then
                x_curr := signed('0' & mixed);
                diff   := shift_left(resize(x_curr - x_prev, 26), 9);
                sum    := y_state + diff;

                -- Multiply by 511/512 = (1 - 2^-9)
                y_state <= sum - shift_right(sum, 9);
                x_prev  <= x_curr;
            end if;
        end if;
    end process hpf_proc;

    -- Output top 16 integer bits (signed two's complement PCM)
    sample_out <= y_state(24 downto 9);
end architecture arch;
