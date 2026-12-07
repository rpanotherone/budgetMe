package com.spenticals;

import com.spenticals.config.properties.SpenticalsProperties;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.boot.context.properties.EnableConfigurationProperties;

@SpringBootApplication
@EnableConfigurationProperties(SpenticalsProperties.class)
public class SpenticalsApplication {

    public static void main(String[] args) {
        SpringApplication.run(SpenticalsApplication.class, args);
    }
}
