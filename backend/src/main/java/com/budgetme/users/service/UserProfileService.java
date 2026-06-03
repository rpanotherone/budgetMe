package com.budgetme.users.service;

import com.budgetme.users.dto.UpdateUserProfileRequest;
import com.budgetme.users.dto.UserProfileResponse;
import java.security.Principal;

public interface UserProfileService {

    UserProfileResponse getCurrentUser(Principal principal);

    UserProfileResponse updateCurrentUser(Principal principal, UpdateUserProfileRequest request);
}
