# Run from nes_apu/ in Questa/ModelSim Transcript: do tb/run_sims.do
vlib work

# Compile design files
vcom -2008 clk_en_gen.vhd
vcom -2008 i2s_driver.vhd
vcom -2008 frame_counter.vhd
vcom -2008 pulse.vhd
vcom -2008 triangle.vhd
vcom -2008 noise.vhd
vcom -2008 mixer.vhd
vcom -2008 apu_rom.vhd
vcom -2008 loader.vhd
vcom -2008 nes_apu.vhd

# Compile testbenches
vcom -2008 tb/tb_clk_en_gen.vhd
vcom -2008 tb/tb_i2s_driver.vhd
vcom -2008 tb/tb_frame_counter.vhd
vcom -2008 tb/tb_pulse.vhd
vcom -2008 tb/tb_triangle.vhd
vcom -2008 tb/tb_noise.vhd
vcom -2008 tb/tb_mixer.vhd
vcom -2008 tb/tb_loader.vhd
vcom -2008 tb/tb_nes_apu.vhd

# Run all self-checking testbenches (transcript output only, no waveforms)
foreach tb {tb_clk_en_gen tb_i2s_driver tb_frame_counter tb_pulse tb_triangle tb_noise tb_mixer tb_loader tb_nes_apu} {
    echo "=== Running $tb ==="
    vsim work.$tb
    run -all
    quit -sim
}
