package com.spenticals.users.service;

import com.spenticals.users.dto.UpdateUserProfileRequest;
import com.spenticals.users.dto.UserProfileResponse;
import java.security.Principal;

public interface UserProfileService {

    UserProfileResponse getCurrentUser(Principal principal);

    UserProfileResponse updateCurrentUser(Principal principal, UpdateUserProfileRequest request);
}
