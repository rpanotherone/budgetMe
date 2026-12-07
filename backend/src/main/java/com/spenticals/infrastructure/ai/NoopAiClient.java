package com.spenticals.infrastructure.ai;

public class NoopAiClient implements AiClient {

    @Override
    public String generateInsight(String prompt) {
        throw new UnsupportedOperationException("AI provider is disabled");
    }
}
