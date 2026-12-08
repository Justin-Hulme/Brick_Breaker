# Run from nes_apu/ in Questa/ModelSim Transcript: do tb/run_audio_wav.do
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

# Compile and run audio capture testbench
vcom -2008 tb/tb_audio_wav.vhd
vsim work.tb_audio_wav
run -all
quit -sim

# Automatically convert vhdl_audio_dump.txt to vhdl_preview.wav if python3 is in PATH
if {[catch {exec python3 tb/dump_to_wav.py} result]} {
    echo "Audio dump saved to vhdl_audio_dump.txt. Run 'python3 tb/dump_to_wav.py' to build vhdl_preview.wav."
} else {
    echo $result
}
