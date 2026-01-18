// app/logic/categoryLogic.ts
import { categoriesData, Category } from "../data/categoriesData";

// Get all categories (sorted by createdOn)
export const getCategories = (): Category[] => {
  return [...categoriesData].sort(
    (a, b) => a.createdOn.getTime() - b.createdOn.getTime()
  );
};

// Get single category
export const getCategoryById = (id: string): Category | null => {
  return categoriesData.find((cat) => cat.id === id) || null;
};

// Add category
export const addCategory = (category: Omit<Category, "id" | "createdOn">): Category => {
  const newCategory: Category = {
    ...category,
    id: Date.now().toString(),
    createdOn: new Date(),
  };
  categoriesData.push(newCategory);
  return newCategory;
};

// Update category
export const updateCategory = (id: string, updated: Partial<Category>): Category | null => {
  const index = categoriesData.findIndex((cat) => cat.id === id);
  if (index === -1) return null;

  categoriesData[index] = {
    ...categoriesData[index],
    ...updated,
  };

  return categoriesData[index];
};

// Delete category
export const deleteCategory = (id: string): void => {
  const index = categoriesData.findIndex((cat) => cat.id === id);
  if (index !== -1) {
    categoriesData.splice(index, 1);
  }
};
