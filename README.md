# Layer-CVaR-VQE-RNA
MATLAB implementation of the adaptive Layer-CVaR-VQE framework for RNA secondary structure prediction, including benchmark datasets and evaluation scripts for seven classical optimization algorithms.


# Adaptive Layer-CVaR-VQE for RNA Secondary Structure Prediction

This repository contains the MATLAB source code and benchmark datasets associated with the manuscript:

**"Quantum Computing for RNA Secondary Structure Prediction: An Adaptive Layered CVaR-VQE Framework with Comprehensive Evaluation of Optimization Algorithms"**

## Overview

Predicting RNA secondary structure is a computationally challenging task. This project implements a **Layer-Conditional Value-at-Risk Variational Quantum Eigensolver (Layer-CVaR-VQE)** architecture. The framework dynamically adjusts the circuit depth through a layered ansatz and benchmarks seven classical optimization algorithms to find the most suitable one for navigating the non-convex energy landscape.

The evaluated optimizers include:
*   Genetic Algorithm (GA)
*   Particle Swarm Optimization (PSO)
*   Pattern Search (PS)
*   Simulated Annealing (SA)
*   Surrogate Optimization (SUR)
*   Simultaneous Perturbation Stochastic Approximation (SPSA)
*   COBYLA

## Repository Structure

```text
├── src/                       # MATLAB source code
│   └── main_LayerVQE.m        # Main script to run the benchmarks
├── data/                      # Benchmark dataset
│   └── rna_benchmark_dataset.xlsx  # 23 RNA sequences and reference structures
├── results/                   # Generated figures and summary CSV files
└── README.md

## Prerequisites:
To run this code, you will need:
-MATLAB (R2023a or later is recommended)
-MATLAB Quantum Computing Toolbox
-Optimization Toolbox (for particleswarm, ga, patternsearch, simulannealbnd, surrogateopt, fmincon)

## How to Run:
Clone this repository to your local machine:
bash:
git clone https://github.com/YourUsername/Layer-CVaR-VQE-RNA.git
-Open MATLAB and navigate to the src/ directory.
-Open the main script (main_LayerVQE.m).
-In the configuration section at the top of the script, select the desired optimization algorithm (e.g., algorithmName = 'GA';).
-Run the script. The results (figures and summary CSV) will be saved in the results/ folder.
