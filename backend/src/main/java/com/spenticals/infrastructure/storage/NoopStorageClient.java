package com.spenticals.infrastructure.storage;

import java.io.InputStream;

public class NoopStorageClient implements StorageClient {

    @Override
    public String upload(String objectKey, InputStream content, String contentType) {
        throw new UnsupportedOperationException("Storage provider is disabled");
    }

    @Override
    public InputStream download(String objectKey) {
        throw new UnsupportedOperationException("Storage provider is disabled");
    }

    @Override
    public void delete(String objectKey) {
        throw new UnsupportedOperationException("Storage provider is disabled");
    }
}
