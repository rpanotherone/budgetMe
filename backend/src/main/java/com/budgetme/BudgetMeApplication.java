package com.budgetme;

import com.budgetme.config.properties.BudgetMeProperties;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.boot.context.properties.EnableConfigurationProperties;

@SpringBootApplication
@EnableConfigurationProperties(BudgetMeProperties.class)
public class BudgetMeApplication {

    public static void main(String[] args) {
        SpringApplication.run(BudgetMeApplication.class, args);
    }
}
