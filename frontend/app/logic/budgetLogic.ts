// logic/budgetLogic.ts

export interface Budget {
  id: string;
  name: string;
  category: string; // categoryId reference
  amount: number;
  createdOn: Date;
  month: number; // 1-12
  year: number;
}

let budgets: Budget[] = [];

export const getBudgets = () => budgets;

export const addBudget = (data: Omit<Budget, "id" | "createdOn">) => {
  const newBudget: Budget = {
    id: Date.now().toString(),
    createdOn: new Date(),
    ...data,
  };
  budgets.push(newBudget);
  return newBudget;
};

export const updateBudget = (
  id: string,
  updates: Partial<Omit<Budget, "id" | "createdOn">>
) => {
  const index = budgets.findIndex((b) => b.id === id);
  if (index !== -1) {
    budgets[index] = { ...budgets[index], ...updates };
  }
};
