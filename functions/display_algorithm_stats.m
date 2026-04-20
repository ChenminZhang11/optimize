function display_algorithm_stats(stats)
    % 显示算法性能统计
    
    fprintf('\n算法性能统计:\n');
    fprintf('===========================================================\n');
    
    fprintf('\n计算统计:\n');
    fprintf('  适应度评估次数: %d\n', stats.fitness_evals);
    fprintf('  平均迭代时间: %.2f 秒\n', stats.avg_time_per_iter);
    fprintf('  总运行时间: %.2f 秒\n', stats.total_time);
    
    if isfield(stats, 'fitness_history')
        fitness_hist = stats.fitness_history;
        fprintf('\n收敛统计:\n');
        fprintf('  初始最优适应度: %.0f\n', fitness_hist(1, 1));
        fprintf('  最终最优适应度: %.0f\n', fitness_hist(end, 1));
        fprintf('  改进幅度: %.1f%%\n', ...
                (fitness_hist(1, 1) - fitness_hist(end, 1)) / fitness_hist(1, 1) * 100);
        
        fprintf('  收敛迭代次数: %d\n', find(fitness_hist(:, 1) <= fitness_hist(end, 1)*1.001, 1));
    end
    
    if isfield(stats, 'iteration_info')
        fprintf('\n迭代信息:\n');
        fprintf('  有效迭代比例: %.1f%%\n', ...
                stats.iteration_info.effective_iterations / stats.iteration_info.total_iterations * 100);
        fprintf('  全局最优更新次数: %d\n', stats.iteration_info.gbest_updates);
    end
end