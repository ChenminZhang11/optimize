%% 主程序：考虑不确定性的发电权交易综合成本优化模型求解程序
% 基于IEEE-30节点系统，采用改进混合粒子群算法(IHPSO)

clear; clc; close all;
warning('off', 'all');

fprintf('================================================================\n');
fprintf('    考虑不确定性的发电权交易综合成本优化模型求解程序\n');
fprintf('              改进混合粒子群算法(IHPSO)\n');
fprintf('================================================================\n\n');

%% 1. 参数设置
addpath('./functions');  % 添加函数路径

% 算法参数
params.N_pop = 50;        % 种群大小
params.K_max = 200;       % 最大迭代次数
params.w_start = 0.9;     % 起始惯性权重
params.w_end = 0.4;       % 终止惯性权重
params.alpha = 3.0;       % 非线性递减系数
params.c1_start = 2.5;    % 起始认知因子
params.c1_end = 1.5;      % 终止认知因子
params.c2_start = 1.5;    % 起始社会因子
params.c2_end = 2.5;      % 终止社会因子
params.beta = 0.2;        % 速度限制因子
params.p_mutation = 0.05; % 变异概率
params.M = 1e6;           % 惩罚系数

% 系统参数
params.N_G = 6;           % 机组总数
params.N_W = 3;           % 风电(可再生能源)机组数
params.N_T = params.N_G - params.N_W; % 常规机组数
params.tau = 4;           % 交易时段长度(小时)
params.S = 10;            % 场景数

% 机组索引：前N_W个是风电，后N_T个是火电
params.wind_idx = 1:params.N_W;
params.thermal_idx = (params.N_W+1):params.N_G;

%% 2. 加载IEEE-30节点系统数据
fprintf('加载IEEE-30节点系统数据...\n');
[system_data, cost_data] = load_ieee30_system();

% 直接合并数据到params
% 系统数据
params.N_bus = system_data.N_bus;
params.N_line = system_data.N_line;
params.N_load = system_data.N_load;
params.Pg_min = system_data.Pg_min;
params.Pg_max = system_data.Pg_max;
params.Pg0 = system_data.Pg0;
params.Pg_nodes = system_data.Pg_nodes;
params.Pd_total = system_data.Pd_total;
params.Qd_total = system_data.Qd_total;
params.line_from = system_data.line_from;
params.line_to = system_data.line_to;
params.line_limit = system_data.line_limit;

% 成本数据
params.lambda_i = cost_data.lambda_i;
params.lambda_rt_plus = cost_data.lambda_rt_plus;
params.lambda_rt_minus = cost_data.lambda_rt_minus;
params.gamma = cost_data.gamma;
params.lambda_loss = cost_data.lambda_loss;
params.c_up_coef = cost_data.c_up_coef;
params.c_dn_coef = cost_data.c_dn_coef;
params.dP_up_max = cost_data.dP_up_max;
params.dP_dn_max = cost_data.dP_dn_max;
params.A_max = cost_data.A_max;

fprintf('IEEE-30系统数据加载完成\n');
fprintf('总负荷: %.1f MW, 机组总数: %d (风电: %d, 火电: %d)\n', ...
        params.Pd_total, length(params.Pg0), ...
        3, length(params.Pg0)-3);

%% 3. 生成风电不确定性场景
fprintf('生成风电不确定性场景...\n');
[scenarios, wind_forecast] = generate_wind_scenarios(params);
params.scenarios = scenarios;
params.wind_forecast = wind_forecast;

%% 4. 计算B系数和GSF矩阵
fprintf('计算B系数和GSF矩阵...\n');
[B_matrix, GSF_matrix] = calculate_network_matrices(params);
params.B_matrix = B_matrix;
params.GSF_matrix = GSF_matrix;

%% 5. 运行IHPSO算法
fprintf('\n开始IHPSO优化...\n');
fprintf('种群大小: %d, 最大迭代: %d, 场景数: %d\n', ...
        params.N_pop, params.K_max, params.S);

[best_solution, best_cost, convergence, stats] = ...
    IHPSO_optimizer(params);

%% 6. 结果显示与分析
fprintf('\n================================================================\n');
fprintf('                       优化结果\n');
fprintf('================================================================\n');

% 显示最优交易方案
display_solution(best_solution, params);

% 显示成本分解
display_cost_breakdown(best_solution, params);

% 显示算法性能统计
display_algorithm_stats(stats);

%% 7. 绘制收敛曲线
figure('Position', [100, 100, 800, 600]);
plot_convergence(convergence, params);

%% 8. 对比分析
fprintf('\n================================================================\n');
fprintf('                       对比分析\n');
fprintf('================================================================\n');

% 对比方案分析
compare_scenarios(best_solution, params);

%% 9. 敏感性分析
fprintf('\n================================================================\n');
fprintf('                       敏感性分析\n');
fprintf('================================================================\n');

sensitivity_analysis(params);

%% 10. 【新增】交流潮流验证
fprintf('\n================================================================\n');
fprintf('                   交流潮流验证\n');
fprintf('================================================================\n');

try
    ac_validation_simple(best_solution, params);
catch ME
    fprintf('交流潮流验证出错: %s\n', ME.message);
    fprintf('请确保已创建 runpf_simple.m 和 create_mpc_from_your_data.m\n');
end

fprintf('\n程序执行完成！\n');