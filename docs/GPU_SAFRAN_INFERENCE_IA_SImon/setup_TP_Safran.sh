#!/bin/bash

source /opt/conda/etc/profile.d/conda.sh

conda create --name TP-Safran python=3.11 -y
conda activate TP-Safran
pip3 install torch torchvision --index-url https://download.pytorch.org/whl/cu132
python -m pip install ipykernel
python -m ipykernel install --user --name TP-Safran --display-name "Python (TP-Safran)"
pip install ipywidgets tqdm matplotlib
pip install onnxscript
pip install tensorrt
pip install nsight_pytorch2xdl

python -c "from torchvision.datasets import Imagenette; print('Téléchargement d\'Imagenette en cours...'); Imagenette(root='./data', split='val', size='160px', download=True); print('Terminé !')"

exec bash