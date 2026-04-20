function [best_solution, best_cost, convergence, stats] = IHPSO_optimizer(params)
    % 改进混合粒子群算法主函数
    
    N_pop = params.N_pop;
    K_max = params.K_max;
    N_G = params.N_G;
    D = N_G*(N_G-1)/2;  % 决策变量维度
    
    % 初始化种群
    [X, V, Pbest, Gbest] = initialize_population(N_pop, D, params);
    
    % 适应度历史记录
    fitness_history = zeros(K_max, 4);  % 记录最优、平均、最差、标准差
    convergence = zeros(K_max, 1);
    
    % 算法统计
    stats.iter_times = zeros(K_max, 1);
    stats.fitness_evals = 0;
    
    fprintf('\n迭代进度: ');
    
    % 主迭代循环
    for k = 1:K_max
        tic;
        
        % 计算当前惯性权重和学习因子
        w = calculate_inertia_weight(k, K_max, params);
        [c1, c2] = calculate_learning_factors(k, K_max, params);
        
        % 计算每个粒子的适应度
        fitness = zeros(N_pop, 1);
        for i = 1:N_pop
            fitness(i) = calculate_fitness(X(i,:), params);
        end
        stats.fitness_evals = stats.fitness_evals + N_pop;
        
        % 更新个体最优
        update_mask = fitness < Pbest.fitness;
        Pbest.X(update_mask, :) = X(update_mask, :);
        Pbest.fitness(update_mask) = fitness(update_mask);
        
        % 更新全局最优
        [min_fitness, min_idx] = min(fitness);
        if min_fitness < Gbest.fitness
            Gbest.X = X(min_idx, :);
            Gbest.fitness = min_fitness;
        end
        
        % 记录收敛信息
        convergence(k) = Gbest.fitness;
        fitness_history(k, :) = [min(fitness), mean(fitness), ...
                                 max(fitness), std(fitness)];
        
        % 更新速度和位置
        V = update_velocity(X, V, Pbest, Gbest, w, c1, c2, k, K_max, params);
        X = update_position(X, V, params);
        
        % 变异操作
        X = apply_mutation(X, Pbest, Gbest, k, K_max, params);
        
        % 边界处理
        X = bound_handling(X, params);
        
        % 记录迭代时间
        stats.iter_times(k) = toc;
        
        % 显示进度
        if mod(k, 20) == 0 || k == K_max
            fprintf('%.0f%% ', k/K_max*100);
        end
    end
    
    fprintf('\n\n优化完成!\n');
    
    % 提取最优解
    best_solution = decode_solution(Gbest.X, params);
    best_cost = Gbest.fitness;
    
    % 统计信息
    stats.fitness_history = fitness_history;
    stats.avg_time_per_iter = mean(stats.iter_times);
    stats.total_time = sum(stats.iter_times);
end

function [X, V, Pbest, Gbest] = initialize_population(N_pop, D, params)
    % 初始化种群
    
    % 位置初始化 (交易量A_ij)
    X_min = -params.A_max;
    X_max = params.A_max;
    X = X_min + (X_max - X_min) * rand(N_pop, D);
    
    % 速度初始化
    V_max = params.beta * (X_max - X_min);
    V = -V_max + 2*V_max * rand(N_pop, D);
    
    % 初始化个体最优
    Pbest.X = X;
    Pbest.fitness = inf(N_pop, 1);
    
    % 初始化全局最优
    Gbest.X = zeros(1, D);
    Gbest.fitness = inf;
end

function w = calculate_inertia_weight(k, K_max, params)
    % 计算非线性递减惯性权重
    w_start = params.w_start;
    w_end = params.w_end;
    alpha = params.alpha;
    
    t = k / K_max;
    w = w_end + (w_start - w_end) * exp(-alpha * t^2);
end

function [c1, c2] = calculate_learning_factors(k, K_max, params)
    % 计算动态学习因子
    c1_start = params.c1_start;
    c1_end = params.c1_end;
    c2_start = params.c2_start;
    c2_end = params.c2_end;
    
    t = k / K_max;
    c1 = c1_start + (c1_end - c1_start) * t;
    c2 = c2_start + (c2_end - c2_start) * t;
end

function fitness = calculate_fitness(x, params)
    % 计算粒子适应度 (总期望成本)
    
    % 解码交易矩阵
    solution = decode_solution(x, params);
    
    % 检查约束并计算惩罚
    penalty = check_constraints(solution, params);
    
    if penalty > 0
        fitness = penalty;  % 返回惩罚值
        return;
    end
    
    % 计算总期望成本
    total_cost = calculate_expected_cost(solution, params);
    
    fitness = total_cost;
end

function V = update_velocity(X, V, Pbest, Gbest, w, c1, c2, k, K_max, params)
    % 更新粒子速度
    
    N_pop = size(X, 1);
    D = size(X, 2);
    
    % 速度限制动态调整
    X_min = -params.A_max;
    X_max = params.A_max;
    V_max_factor = params.beta * (1 - k/K_max);
    V_max = V_max_factor * (X_max - X_min);
    
    % 随机因子
    r1 = rand(N_pop, D);
    r2 = rand(N_pop, D);
    
    % 速度更新公式
    V = w * V + c1 * r1 .* (Pbest.X - X) + c2 * r2 .* (Gbest.X - X);
    
    % 速度边界限制
    V = min(max(V, -V_max), V_max);
end

function X = update_position(X, V, params)
    % 更新粒子位置
    X = X + V;
end

function X = apply_mutation(X, Pbest, Gbest, k, K_max, params)
    % 柯西变异操作
    
    N_pop = size(X, 1);
    D = size(X, 2);
    
    % 变异概率随迭代减小
    p_mut = params.p_mutation * (1 - k/K_max);
    
    % 生成柯西分布随机数
    cauchy_rand = trnd(1, N_pop, D);  % t分布自由度为1即为柯西分布
    
    % 应用变异
    mutate_mask = rand(N_pop, D) < p_mut;
    X(mutate_mask) = X(mutate_mask) + 0.1 * cauchy_rand(mutate_mask);
end

function X = bound_handling(X, params)
    % 边界处理
    X_min = -params.A_max;
    X_max = params.A_max;
    
    % 反射边界处理
    below = X < X_min;
    above = X > X_max;
    
    X(below) = 2*X_min - X(below);
    X(above) = 2*X_max - X(above);
    
    % 二次边界检查
    X = min(max(X, X_min), X_max);
end