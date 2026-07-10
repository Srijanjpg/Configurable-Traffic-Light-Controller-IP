#!/bin/sh

set -e

iverilog -g2012 -o sim.out traffic_light_fsm.v tb_traffic_light.v
vvp sim.out
