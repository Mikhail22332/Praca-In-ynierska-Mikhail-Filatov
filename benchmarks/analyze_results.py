import csv
from collections import defaultdict
from typing import Dict, List, Tuple
from pathlib import Path

class AlgorithmStats:
    def __init__(self, algorithm_name: str):
        self.algorithm_name = algorithm_name
        self.companies = []
        self.times = []
        self.min_companies = None
    
    def add_result(self, companies: int, time_ms: int):
        self.companies.append(companies)
        self.times.append(time_ms)
        if self.min_companies is None or companies < self.min_companies:
            self.min_companies = companies
    
    def get_avg_companies(self) -> float:
        return sum(self.companies) / len(self.companies) if self.companies else 0.0
    
    def get_avg_time(self) -> float:
        return sum(self.times) / len(self.times) if self.times else 0.0
    
    def get_std_companies(self) -> float:
        if not self.companies:
            return 0.0
        avg = self.get_avg_companies()
        variance = sum((x - avg) ** 2 for x in self.companies) / len(self.companies)
        return variance ** 0.5
    
    def get_std_time(self) -> float:
        if not self.times:
            return 0.0
        avg = self.get_avg_time()
        variance = sum((x - avg) ** 2 for x in self.times) / len(self.times)
        return variance ** 0.5

def load_results(csv_path: str) -> Dict[str, Dict[str, AlgorithmStats]]:
    results = defaultdict(lambda: defaultdict(lambda: AlgorithmStats("")))
    
    with open(csv_path, 'r', encoding='utf-8') as f:
        reader = csv.DictReader(f)
        for row in reader:
            basket_id = row['BasketID']
            algorithm = row['Algorithm']
            companies = int(row['ResultCompanies'])
            time_ms = int(row['TimeMS'])
            
            if results[basket_id][algorithm].algorithm_name == "":
                results[basket_id][algorithm] = AlgorithmStats(algorithm)
            
            results[basket_id][algorithm].add_result(companies, time_ms)
    
    return results

def find_global_minimum(results: Dict[str, Dict[str, AlgorithmStats]]) -> int:
    global_min = None
    for basket_stats in results.values():
        for algo_stats in basket_stats.values():
            if algo_stats.min_companies is not None:
                if global_min is None or algo_stats.min_companies < global_min:
                    global_min = algo_stats.min_companies
    return global_min

def rank_algorithms(basket_stats: Dict[str, AlgorithmStats], global_min: int) -> List[Tuple[str, AlgorithmStats, float]]:
    ranked = []
    
    for algo_name, stats in basket_stats.items():
        avg_companies = stats.get_avg_companies()
        avg_time = stats.get_avg_time()
        
        score = avg_companies * 1000 + avg_time
        
        ranked.append((algo_name, stats, score))
    
    ranked.sort(key=lambda x: (x[1].get_avg_companies(), x[1].get_avg_time()))
    
    return ranked

def analyze_results(csv_path: str):
    results = load_results(csv_path)
    global_min = find_global_minimum(results)
    
    output_dir = Path(csv_path).parent
    basket_analysis_csv = output_dir / 'basket_analysis.csv'
    summary_csv = output_dir / 'algorithm_summary.csv'
    
    print("=" * 100)
    print("BENCHMARK RESULTS ANALYSIS")
    print("=" * 100)
    print(f"\nGlobal minimum companies found: {global_min}")
    print("\n" + "=" * 100)
    
    basket_rows = []
    
    for basket_id in sorted(results.keys()):
        basket_stats = results[basket_id]
        ranked = rank_algorithms(basket_stats, global_min)
        
        print(f"\n{basket_id}")
        print("-" * 100)
        print(f"{'Rank':<6} {'Algorithm':<25} {'Avg Companies':<15} {'Std Dev':<12} {'Avg Time (ms)':<15} {'Std Dev':<12} {'Min Found':<12} {'Best?':<8}")
        print("-" * 100)
        
        best_avg_companies = ranked[0][1].get_avg_companies()
        best_min_companies = min(s.min_companies for _, s, _ in ranked if s.min_companies is not None)
        
        for rank, (algo_name, stats, _) in enumerate(ranked, 1):
            avg_companies = stats.get_avg_companies()
            std_companies = stats.get_std_companies()
            avg_time = stats.get_avg_time()
            std_time = stats.get_std_time()
            min_companies = stats.min_companies if stats.min_companies is not None else -1
            
            is_best_avg = "YES" if abs(avg_companies - best_avg_companies) < 0.01 else ""
            is_best_min = "MIN" if min_companies == best_min_companies else ""
            best_marker = is_best_min if is_best_min else is_best_avg
            
            print(f"{rank:<6} {algo_name:<25} {avg_companies:<15.2f} {std_companies:<12.2f} "
                  f"{avg_time:<15.2f} {std_time:<12.2f} {min_companies:<12} {best_marker:<8}")
            
            basket_rows.append({
                'BasketID': basket_id,
                'Rank': rank,
                'Algorithm': algo_name,
                'AvgCompanies': round(avg_companies, 2),
                'StdDevCompanies': round(std_companies, 2),
                'AvgTimeMS': round(avg_time, 2),
                'StdDevTimeMS': round(std_time, 2),
                'MinFound': min_companies,
                'IsBest': best_marker
            })
        
        print("-" * 100)
    
    with open(basket_analysis_csv, 'w', newline='', encoding='utf-8') as f:
        writer = csv.DictWriter(f, fieldnames=[
            'BasketID', 'Rank', 'Algorithm', 'AvgCompanies', 'StdDevCompanies',
            'AvgTimeMS', 'StdDevTimeMS', 'MinFound', 'IsBest'
        ])
        writer.writeheader()
        writer.writerows(basket_rows)
    
    print(f"\nBasket analysis saved to: {basket_analysis_csv}")
    
    print("\n" + "=" * 100)
    print("SUMMARY BY ALGORITHM (across all baskets)")
    print("=" * 100)
    
    algorithm_summary = defaultdict(lambda: {'companies': [], 'times': [], 'min_companies': []})
    
    for basket_stats in results.values():
        for algo_name, stats in basket_stats.items():
            algorithm_summary[algo_name]['companies'].extend(stats.companies)
            algorithm_summary[algo_name]['times'].extend(stats.times)
            if stats.min_companies is not None:
                algorithm_summary[algo_name]['min_companies'].append(stats.min_companies)
    
    summary_ranked = []
    for algo_name, data in algorithm_summary.items():
        avg_companies = sum(data['companies']) / len(data['companies']) if data['companies'] else 0.0
        avg_time = sum(data['times']) / len(data['times']) if data['times'] else 0.0
        overall_min = min(data['min_companies']) if data['min_companies'] else None
        score = avg_companies * 1000 + avg_time
        summary_ranked.append((algo_name, avg_companies, avg_time, overall_min, score))
    
    summary_ranked.sort(key=lambda x: (x[1], x[2]))
    
    print(f"\n{'Rank':<6} {'Algorithm':<25} {'Avg Companies':<15} {'Avg Time (ms)':<15} {'Overall Min':<15}")
    print("-" * 100)
    
    summary_rows = []
    for rank, (algo_name, avg_companies, avg_time, overall_min, _) in enumerate(summary_ranked, 1):
        min_str = str(overall_min) if overall_min is not None else "N/A"
        print(f"{rank:<6} {algo_name:<25} {avg_companies:<15.2f} {avg_time:<15.2f} {min_str:<15}")
        
        summary_rows.append({
            'Rank': rank,
            'Algorithm': algo_name,
            'AvgCompanies': round(avg_companies, 2),
            'AvgTimeMS': round(avg_time, 2),
            'OverallMin': overall_min if overall_min is not None else 'N/A'
        })
    
    with open(summary_csv, 'w', newline='', encoding='utf-8') as f:
        writer = csv.DictWriter(f, fieldnames=[
            'Rank', 'Algorithm', 'AvgCompanies', 'AvgTimeMS', 'OverallMin'
        ])
        writer.writeheader()
        writer.writerows(summary_rows)
    
    print(f"\nAlgorithm summary saved to: {summary_csv}")
    print("=" * 100)

if __name__ == "__main__":
    csv_file = Path(__file__).parent / 'benchmark_results.csv'
    if not csv_file.exists():
        print(f"Error: {csv_file} not found!")
        exit(1)
    
    analyze_results(str(csv_file))

