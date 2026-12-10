# Run from the project root in Questa/ModelSim Transcript: do tb/run_sims.do
vlib work

# Compile design files under test
vcom -2008 brick.vhd
vcom -2008 paddle.vhd
vcom -2008 ball.vhd
vcom -2008 dynamic_counter.vhd
vcom -2008 sfx.vhd

# Compile testbenches
vcom -2008 tb/tb_brick.vhd
vcom -2008 tb/tb_paddle.vhd
vcom -2008 tb/tb_ball.vhd
vcom -2008 tb/tb_sfx.vhd

# Run all self-checking testbenches
foreach tb {tb_brick tb_paddle tb_ball tb_sfx} {
    echo "=== Running $tb ==="
    vsim work.$tb
    run -all
    quit -sim
}
