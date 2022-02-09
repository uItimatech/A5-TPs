#!/bin/bash
export DATA_TP_TOMOBAYES="/partage/public/ngac/tomo_gpi/data_TP_TomoBayes/"
if [ ! -d "/tmp/data_TP_TomoBayes/data3D_0256" ] 
then
  	cp -r "$DATA_TP_TOMOBAYES" /tmp
fi
export CURRENTDIR='pwd'
export TOMO_GPI=/partage/public/ngac/tomo_gpi
export MATLABPATH=$TOMO_GPI/TomoBayes/Matlab/Tomo8:$MATLABPATH
export MATLABPATH=$MATLABPATH:$TOMO_GPI/TomoGPI/
export MATLABPATH=$TOMO_GPI/TomoBayes/build:$MATLABPATH
export MATLABPATH=$CURRENT_DIR:$MATLABPATH
export PATH=$TOMO_GPI/TomoBayes/build/:$PATH
#alias matlab_TomoBayes='LD_PRELOAD=/usr/lib/gcc/x86_64-linux-gnu/5/libstdc++.so matlab'
cd /tmp/data_TP_TomoBayes/data3D_0128/phantom3D_0006_shepp/
#matlab_TomoBayes &
matlab &
