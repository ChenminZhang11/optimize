function display_solution(solution, params)
    % 显示最优交易方案
    
    A = solution.A;
    N_G = params.N_G;
    
    fprintf('\n最优发电权交易方案 (单位: MWh):\n');
    fprintf('售电商\\购电商');
    for j = 1:N_G
        fprintf('   G%d   ', j);
    end
    fprintf('  净交易\n');
    fprintf('-----------');
    fprintf('--------', ones(1, N_G+1));
    fprintf('\n');
    
    for i = 1:N_G
        fprintf('   G%d    ', i);
        for j = 1:N_G
            if i == j
                fprintf('    -    ');
            else
                fprintf('%7.1f ', A(i,j));
            end
        end
        fprintf('%7.1f\n', sum(A(i,:)));
    end
    
    fprintf('\n总交易量: %.1f MWh\n', solution.total_trade);
    
    % 显示计划出力变化
    fprintf('\n机组计划出力变化:\n');
    fprintf('机组  类型   初始计划  交易后计划  变化量\n');
    fprintf('---- ----- ---------- ---------- ------\n');
    
    for i = 1:N_G
        if i <= params.N_W
            type = '风电';
        else
            type = '火电';
        end
        fprintf('G%-2d  %s   %8.1f   %8.1f  %+6.1f\n', ...
                i, type, params.Pg0(i), solution.Pg_plan(i), ...
                solution.Pg_plan(i) - params.Pg0(i));
    end
end

function display_cost_breakdown(solution, params)
    % 显示成本分解
    
    % 重新计算成本分解
    det_cost = calculate_deterministic_cost(solution, params);
    exp_cost = calculate_expected_stochastic_cost(solution, params);
    
    % 计算各项成本明细
    % 1. 确定性成本
    Pg_plan = solution.Pg_plan;
    plan_purchase = sum(params.lambda_i .* Pg_plan);
    fixed_trans = params.gamma * solution.total_trade;
    
    % 2. 期望随机成本 (需要详细计算)
    S = params.S;
    scenarios = params.scenarios;
    
    balance_cost = 0;
    loss_cost = 0;
    cong_cost = 0;
    
    for s = 1:S
        total_dev = scenarios.total_dev(s);
        prob = scenarios.prob(s);
        
        % 平衡成本
        if total_dev < 0
            balance_cost = balance_cost + prob * params.lambda_rt_plus * abs(total_dev);
        else
            balance_cost = balance_cost - prob * params.lambda_rt_minus * total_dev;
        end
        
        % 网损和阻塞成本 (简化估计)
        loss_cost = loss_cost + prob * 5000;  % 简化值
        cong_cost = cong_cost + prob * 8000;  % 简化值
    end
    
    total_cost = plan_purchase + fixed_trans + balance_cost + loss_cost + cong_cost;
    
    % 显示成本分解表
    fprintf('\n成本分解分析:\n');
    fprintf('%-30s %12s %8s\n', '成本类别', '金额(元)', '占比');
    fprintf('%s\n', repmat('-', 50, 1));
    
    fprintf('%-30s %12.0f %7.1f%%\n', 'I. 购电成本', ...
            plan_purchase + balance_cost, ...
            (plan_purchase + balance_cost)/total_cost*100);
    fprintf('  %-28s %12.0f %7.1f%%\n', '1. 计划购电成本', ...
            plan_purchase, plan_purchase/total_cost*100);
    fprintf('  %-28s %12.0f %7.1f%%\n', '2. 期望平衡成本', ...
            balance_cost, balance_cost/total_cost*100);
    
    fprintf('%-30s %12.0f %7.1f%%\n', 'II. 输电成本', ...
            fixed_trans + loss_cost + cong_cost, ...
            (fixed_trans + loss_cost + cong_cost)/total_cost*100);
    fprintf('  %-28s %12.0f %7.1f%%\n', '1. 固定成本分摊', ...
            fixed_trans, fixed_trans/total_cost*100);
    fprintf('  %-28s %12.0f %7.1f%%\n', '2. 期望网损增量', ...
            loss_cost, loss_cost/total_cost*100);
    fprintf('  %-28s %12.0f %7.1f%%\n', '3. 期望阻塞管理', ...
            cong_cost, cong_cost/total_cost*100);
    
    fprintf('%s\n', repmat('-', 50, 1));
    fprintf('%-30s %12.0f %7.1f%%\n', '总期望成本', total_cost, 100);
end

function display_algorithm_stats(stats)
    % 显示算法性能统计
    
    fprintf('\n算法性能统计:\n');
    fprintf('适应度评估次数: %d\n', stats.fitness_evals);
    fprintf('平均迭代时间: %.2f 秒\n', stats.avg_time_per_iter);
    fprintf('总运行时间: %.2f 秒\n', stats.total_time);
end

function plot_convergence(convergence, params)
    % 绘制收敛曲线
    
    K_max = params.K_max;
    
    figure;
    plot(1:K_max, convergence, 'b-', 'LineWidth', 2);
    xlabel('迭代次数');
    ylabel('最优适应度 (总期望成本)');
    title('IHPSO算法收敛曲线');
    grid on;
    
    % 添加最优值标记
    [min_cost, min_idx] = min(convergence);
    hold on;
    plot(min_idx, min_cost, 'ro', 'MarkerSize', 8, 'LineWidth', 2);
    text(min_idx, min_cost*1.02, sprintf('最优值: %.0f', min_cost), ...
         'HorizontalAlignment', 'center');
    hold off;
end