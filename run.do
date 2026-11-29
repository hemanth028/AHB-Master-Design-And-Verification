# Functional coverage
#vlib work
#vlog list.svh
#vsim -novopt -suppress 12110 top
#add wave -position insertpoint sim:/top/pif/*
#run -all
#quit -f

vlib work
vlog list.svh
vopt work.top +cover=bcestf -o write_read
vsim -coverage -assertcover -assertdebug write_read
add wave -position insertpoint sim:/top/pif/*
add wave -position insertpoint sim:/top/*
onfinish stop
run -all
assertion report -recursive
if {[file exists exclusion.do]} { do exclusion.do }
coverage save cov_1.ucdb
vcover report -html -htmldir coverage_report cov_1.ucdb
