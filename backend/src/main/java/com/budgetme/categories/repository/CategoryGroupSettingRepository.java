package com.budgetme.categories.repository;

import com.budgetme.categories.entity.CategoryGroupSetting;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

/** Per-group overrides; every read is scoped by the group the caller was authorised for. */
public interface CategoryGroupSettingRepository extends Repository<CategoryGroupSetting, UUID> {

    <S extends CategoryGroupSetting> S saveAndFlush(S setting);

    void delete(CategoryGroupSetting setting);

    @Query("select s from CategoryGroupSetting s join fetch s.category where s.group.id = :groupId")
    List<CategoryGroupSetting> findAllOfGroup(@Param("groupId") UUID groupId);

    @Query("select s from CategoryGroupSetting s where s.group.id = :groupId and s.category.id = :categoryId")
    Optional<CategoryGroupSetting> findOne(@Param("groupId") UUID groupId, @Param("categoryId") UUID categoryId);

    @Modifying(flushAutomatically = true)
    @Query("delete from CategoryGroupSetting s where s.category.id = :categoryId")
    void deleteAllOfCategory(@Param("categoryId") UUID categoryId);
}
