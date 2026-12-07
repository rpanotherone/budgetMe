package com.spenticals.infrastructure.storage;

import java.io.InputStream;

public interface StorageClient {

    String upload(String objectKey, InputStream content, String contentType);

    InputStream download(String objectKey);

    void delete(String objectKey);
}
