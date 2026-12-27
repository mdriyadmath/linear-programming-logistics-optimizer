# linear-programming-logistics-optimizer
Data-driven logistics and resource allocation optimizer combining demand analysis with Linear Programming (MATLAB).
# Seasonal Demand Analysis & Logistics Cost Optimization (MATLAB)

An end-to-end MATLAB workflow for analyzing seasonal multi-region demand (5 regions across 365 days) and solving warehouse-to-region transportation cost minimization using linear programming.

## Mathematical Formulation
Given warehouses $i \in \{W1, W2, W3\}$ with daily capacity $S_i$ and regions $j \in \{R1, \dots, R5\}$ with daily demand $d_j$ and unit shipping cost $c_{ij}$:
$$\min \sum_{i=1}^{3} \sum_{j=1}^{5} c_{ij} x_{ij}$$
subject to:
$$\sum_{j=1}^{5} x_{ij} \le S_i \quad \forall i, \qquad \sum_{i=1}^{3} x_{ij} \ge d_j \quad \forall j, \qquad x_{ij} \ge 0$$

## Project Structure
- `data/demand_data.csv` — Synthetic 365-day dataset across 5 regions (`R1`–`R5`) and 3 warehouses (`W1`–`W3`) with ~2% injected `NaN` values.
- `src/01_demand_analysis.m` — Missing value interpolation, regional summary statistics, `results/cleaned_demand_data.csv`, and monthly demand trend (`results/demand_monthly_trend.png`).
- > **Note on Data Cleaning:** In `results/cleaned_demand_data.csv`, the original `Demand` column is preserved with raw entries (including `NaN` values) for auditability, while the imputed values are stored in the `Demand_Clean` column using linear interpolation.
- `src/02_optimize_logistics.m` — Linear programming solver (`linprog` with minimum-cost fallback) for mean and peak demand scenarios, outputting `results/optimization_summary.csv` and `results/optimal_shipment_peak.png`.

## Key Results (Baseline Dataset)
- **Cleaned Mean Daily Demand:** `111.08` units overall (`R3` highest at `150.53`, `R4` lowest at `81.13`).
- **Minimum Daily Transport Cost (Capacities `[280, 260, 270]`):**
  - Mean demand (`555.39` units): **`$2,388.79`**
  - Peak demand (`807.00` units): **`$3,613.40`**

## Methodology & Key Observations

Missing demand entries (`NaN`) in the raw dataset (`Demand` column) were preserved for traceability and imputed into a separate `Demand_Clean` column using region-wise linear interpolation (`fillmissing` with `'linear'` and `'EndValues', 'nearest'`), ensuring smooth seasonal continuity without distorting day-to-day trends. To minimize transportation costs under warehouse capacity constraints, the model uses MATLAB's linear programming solver (`linprog`) for guaranteed global optimality, with a greedy minimum-cost fallback so the script remains runnable even in environments without the Optimization Toolbox. Comparing the two scenarios shows that meeting **Peak Demand** requires substantially higher total shipment volume and utilizes warehouse capacity much more tightly than **Mean Demand**, increasing daily transportation costs and shifting allocations toward higher-cost routes once cheaper warehouse capacities are exhausted.

## Results & Visualizations

![Monthly Demand Trend](results/demand_monthly_trend.png)

![Optimal Shipment Peak](results/optimal_shipment_peak.png)
