function display_cost_breakdown(solution, params)
    % 显示成本分解分析
    
    fprintf('\n成本分解分析:\n');
    fprintf('===========================================================\n');
    
    % 计算各项成本
    [total_cost, cost_details] = calculate_detailed_costs(solution, params);
    
    % 显示详细表格
    fprintf('\n%-35s %15s %10s\n', '成本类别', '金额(元)', '占比');
    fprintf('%s\n', repmat('-', 65, 1));
    
    fprintf('%-35s %15.0f %9.1f%%\n', 'I. 总购电成本', ...
            cost_details.total_purchase, cost_details.total_purchase/total_cost*100);
    fprintf('  %-33s %15.0f %9.1f%%\n', '1. 计划购电成本', ...
            cost_details.plan_purchase, cost_details.plan_purchase/total_cost*100);
    fprintf('  %-33s %15.0f %9.1f%%\n', '2. 期望平衡成本', ...
            cost_details.balance_cost, cost_details.balance_cost/total_cost*100);
    
    fprintf('\n%-35s %15.0f %9.1f%%\n', 'II. 总输电成本', ...
            cost_details.total_transmission, cost_details.total_transmission/total_cost*100);
    fprintf('  %-33s %15.0f %9.1f%%\n', '1. 固定成本分摊', ...
            cost_details.fixed_trans, cost_details.fixed_trans/total_cost*100);
    fprintf('  %-33s %15.0f %9.1f%%\n', '2. 期望网损增量', ...
            cost_details.loss_cost, cost_details.loss_cost/total_cost*100);
    fprintf('  %-33s %15.0f %9.1f%%\n', '3. 期望阻塞管理', ...
            cost_details.cong_cost, cost_details.cong_cost/total_cost*100);
    
    fprintf('%s\n', repmat('-', 65, 1));
    fprintf('%-35s %15.0f %9.1f%%\n', '总期望成本', total_cost, 100);
    
    % 显示成本构成图
    fprintf('\n成本构成分析:\n');
    
    costs = [cost_details.plan_purchase, cost_details.balance_cost, ...
             cost_details.fixed_trans, cost_details.loss_cost, cost_details.cong_cost];
    labels = {'计划购电', '期望平衡', '固定输电', '期望网损', '期望阻塞'};
    
    for i = 1:length(costs)
        fprintf('  %-20s: %10.0f元 (%5.1f%%)\n', ...
                labels{i}, costs(i), costs(i)/total_cost*100);
    end
    
    % 显示关键指标
    fprintf('\n关键指标:\n');
    fprintf('  单位电量总成本: %.2f 元/MWh\n', total_cost / (sum(solution.Pg_plan) + abs(sum(cost_details.balance_cost)/350)));
    fprintf('  交易成本占比: %.1f%%\n', (cost_details.fixed_trans + cost_details.loss_cost + cost_details.cong_cost)/total_cost*100);
    fprintf('  不确定性成本占比: %.1f%%\n', (cost_details.balance_cost + cost_details.loss_cost + cost_details.cong_cost)/total_cost*100);
end

function [total_cost, cost_details] = calculate_detailed_costs(solution, params)
    % 计算详细成本
    
    % 确定性成本
    cost_details.plan_purchase = sum(params.lambda_i .* solution.Pg_plan);
    cost_details.fixed_trans = params.gamma * solution.total_trade;
    
    % 期望随机成本
    S = params.S;
    scenarios = params.scenarios;
    
    cost_details.balance_cost = 0;
    cost_details.loss_cost = 0;
    cost_details.cong_cost = 0;
    
    for s = 1:S
        total_dev = scenarios.total_dev(s);
        prob = scenarios.prob(s);
        
        % 平衡成本
        if total_dev < 0
            cost_details.balance_cost = cost_details.balance_cost + ...
                prob * params.lambda_rt_plus * abs(total_dev);
        else
            cost_details.balance_cost = cost_details.balance_cost - ...
                prob * params.lambda_rt_minus * total_dev;
        end
        
        % 网损成本（简化估计）
        base_loss = 5000;  % 基础网损成本
        wind_effect = abs(total_dev) * 50;  % 风电偏差影响
        cost_details.loss_cost = cost_details.loss_cost + ...
            prob * (base_loss + wind_effect);
        
        % 阻塞成本（简化估计）
        base_cong = 8000;  % 基础阻塞成本
        wind_cong_effect = abs(total_dev) * 80;  % 风电偏差影响
        cost_details.cong_cost = cost_details.cong_cost + ...
            prob * (base_cong + wind_cong_effect);
    end
    
    % 汇总
    cost_details.total_purchase = cost_details.plan_purchase + cost_details.balance_cost;
    cost_details.total_transmission = cost_details.fixed_trans + ...
        cost_details.loss_cost + cost_details.cong_cost;
    
    total_cost = cost_details.total_purchase + cost_details.total_transmission;
end