import pandas as pd
import matplotlib.pyplot as plt
import seaborn as sns

def analyze_grid_search_results(csv_path: str):
    """
    Loads, analyzes, and visualizes the Grid Search results for the ILS algorithm,
    including a thinner benchmark line drawn behind the plots.
    """
    try:
        df = pd.read_csv(csv_path)
    except FileNotFoundError:
        print(f"Error: The file was not found at the path '{csv_path}'")
        return

    # --- 1. General Information & Overall Best Configuration ---
    print("--- 1. General Information ---")
    print(f"Loaded {len(df)} total runs from the CSV file.")

    best_run = df.loc[df.sort_values(by=['resultCompanies', 'timeMs']).index[0]]
    overall_min_companies = best_run['resultCompanies']

    print("\n--- 2. Overall Best Configuration Found ('The Champion') ---")
    print(best_run)
    print(f"\nBenchmark for plots will be set at: {overall_min_companies} companies.")
    print("-" * 60)

    # --- 2. Aggregated Analysis by Parameter (Console Output) ---
    print("\n--- 3. Impact of 'acceptancePolicy' ---")
    policy_analysis = df.groupby('acceptancePolicy')['resultCompanies'].agg(['mean', 'min', 'std']).sort_values(by='mean')
    print(policy_analysis)

    print("\n--- 4. Impact of 'increaseStep' ---")
    increase_step_analysis = df.groupby('increaseStep')['resultCompanies'].agg(['mean', 'min', 'std']).sort_values(by='mean')
    print(increase_step_analysis)

    print("\n--- 5. Impact of 'maxRemovalPercent' ---")
    max_removal_analysis = df.groupby('maxRemovalPercent')['resultCompanies'].agg(['mean', 'min', 'std']).sort_values(by='mean')
    print(max_removal_analysis)

    # --- 3. Visualization for Deeper Insight ---
    sns.set_theme(style="whitegrid")
    print("\n--- 6. Generating Visualizations ---")

    # Plot 1: How 'increaseStep' affects the distribution of results
    plt.figure(figsize=(12, 7))

    # --- MODIFIED: Draw the line first using zorder ---
    plt.axhline(y=overall_min_companies, color='red', linestyle='-', linewidth=1.5, label=f'Overall Best ({overall_min_companies})', zorder=0)

    sns.boxplot(x='increaseStep', y='resultCompanies', data=df)
    plt.legend()
    plt.title('Distribution of Results by Adaptation Step (increaseStep)', fontsize=16)
    plt.xlabel('increaseStep Value', fontsize=12)
    plt.ylabel('Final Number of Companies', fontsize=12)
    plt.savefig('analysis_increaseStep.png')
    print("✓ Plot saved as 'analysis_increaseStep.png'")

    # Plot 2: How 'maxRemovalPercent' affects the distribution of results
    plt.figure(figsize=(12, 7))

    # --- MODIFIED: Draw the line first using zorder ---
    plt.axhline(y=overall_min_companies, color='red', linestyle='-', linewidth=1.5, label=f'Overall Best ({overall_min_companies})', zorder=0)

    sns.boxplot(x='maxRemovalPercent', y='resultCompanies', data=df)
    plt.legend()
    plt.title('Distribution of Results by Max Perturbation Strength', fontsize=16)
    plt.xlabel('maxRemovalPercent Value', fontsize=12)
    plt.ylabel('Final Number of Companies', fontsize=12)
    plt.savefig('analysis_maxRemovalPercent.png')
    print("✓ Plot saved as 'analysis_maxRemovalPercent.png'")

    # Plot 3: A direct comparison of the two acceptance policies
    plt.figure(figsize=(12, 7))

    # --- MODIFIED: Draw the line first using zorder ---
    plt.axhline(y=overall_min_companies, color='red', linestyle='-', linewidth=1.5, label=f'Overall Best ({overall_min_companies})', zorder=0)

    sns.boxplot(x='acceptancePolicy', y='resultCompanies', data=df)
    plt.legend()
    plt.title('Comparison of Solution Quality and Stability by Acceptance Policy', fontsize=16)
    plt.xlabel('Acceptance Policy', fontsize=12)
    plt.ylabel('Final Number of Companies', fontsize=12)
    plt.savefig('analysis_acceptancePolicy.png')
    print("✓ Plot saved as 'analysis_acceptancePolicy.png'")

    # ---Plot 4 for initialRemovalPercent ---
    plt.figure(figsize=(12, 7))
    plt.axhline(y=overall_min_companies, color='red', linestyle='-', linewidth=1.5, label=f'Overall Best ({overall_min_companies})', zorder=0)
    sns.boxplot(x='initialRemovalPercent', y='resultCompanies', data=df)
    plt.legend()
    plt.title('Distribution of Results by Initial Perturbation Strength', fontsize=16)
    plt.xlabel('initialRemovalPercent Value', fontsize=12)
    plt.ylabel('Final Number of Companies', fontsize=12)
    plt.savefig('analysis_initialRemovalPercent.png')
    print("✓ Plot saved as 'analysis_initialRemovalPercent.png'")


if __name__ == '__main__':
    csv_file_path = 'benchmarks/adaptive_ils_grid_search_results.csv'
    analyze_grid_search_results(csv_file_path)