import pandas as pd
from pathlib import Path

CSV = Path('tabu_param_grid_results.csv')

def load_df(csv_path: Path) -> pd.DataFrame:
    df = pd.read_csv(csv_path)
    if 'stochastic' not in df.columns:
        df['stochastic'] = 0
    if 'is_valid' in df.columns:
        df = df[df['is_valid'] == 1]
    return df.copy()

PARAM_COLS = [
    'maxCompaniesToEvaluate_fraction',
    'maxAddCandidates_fraction_of_evaluate',
    'maxRemovalCandidates_fraction_of_initial',
    'tabuTenure_fraction_of_initial',
]

SHOW_COLS = PARAM_COLS + [
    'result_companies', 'time_ms'
]

def summarize(df: pd.DataFrame) -> pd.DataFrame:
    grouped = (df.groupby(['stochastic'] + PARAM_COLS, dropna=False)
                 .agg(
                     result_companies=('result_companies', 'median'),
                     time_ms=('time_ms', 'median'),
                 )
                 .reset_index())
    grouped['result_companies'] = grouped['result_companies'].astype(int)
    grouped['time_ms'] = grouped['time_ms'].astype(int)
    return grouped

def to_table(df: pd.DataFrame, title: str, max_rows: int = 20) -> None:
    cols = SHOW_COLS
    df = df[cols].head(max_rows).copy()

    # widths
    widths = {c: max(len(c), *(len(str(v)) for v in df[c].values)) for c in cols}
    line = '+' + '+'.join('-' * (widths[c] + 2) for c in cols) + '+'

    print('\n' + title)
    print(line)
    # header
    header = '|' + '|'.join(f' {c:<{widths[c]}} ' for c in cols) + '|'
    print(header)
    print(line)
    # rows
    for _, row in df.iterrows():
        print('|' + '|'.join(f' {str(row[c]):<{widths[c]}} ' for c in cols) + '|')
    print(line)

def save_table_csv(df: pd.DataFrame, out_path: Path, max_rows: int = 20) -> None:
    cols = SHOW_COLS
    df[cols].head(max_rows).to_csv(out_path, index=False)

def main():
    df = load_df(CSV)
    if df.empty:
        print('No data in CSV.')
        return

    agg = summarize(df)

    # Deterministic TOP-20 (lexicographic by companies, time)
    det = agg[agg['stochastic'] == 0].sort_values(['result_companies', 'time_ms'], ascending=[True, True])
    to_table(det, 'DETERMINISTIC: TOP-20 by (companies, time_ms)', max_rows=20)
    save_table_csv(det, Path('tabu_top50_deterministic.csv'), max_rows=50)

    # Stochastic TOP-20 (lexicographic by companies, time)
    stoch = agg[agg['stochastic'] == 1].sort_values(['result_companies', 'time_ms'], ascending=[True, True])
    to_table(stoch, 'STOCHASTIC: TOP-20 by (companies, time_ms)', max_rows=20)
    save_table_csv(stoch, Path('tabu_top50_stochastic.csv'), max_rows=50)

if __name__ == '__main__':
    main()