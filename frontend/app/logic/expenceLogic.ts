// logic/ExpenceLogic.ts

export interface Expence {
  id: string;
  name: string;
  category: string; // categoryId reference
  amount: number;
  createdOn: Date;
  month: number; // 1-12
  year: number;
}

let expences: Expence[] = [];

export const getExpences = () => expences;

export const addExpence = (data: Omit<Expence, "id" | "createdOn">) => {
  const newExpence: Expence = {
    id: Date.now().toString(),
    createdOn: new Date(),
    ...data,
  };
  expences.push(newExpence);
  return newExpence;
};

export const updateExpence = (
  id: string,
  updates: Partial<Omit<Expence, "id" | "createdOn">>
) => {
  const index = expences.findIndex((b) => b.id === id);
  if (index !== -1) {
    expences[index] = { ...expences[index], ...updates };
  }
};
