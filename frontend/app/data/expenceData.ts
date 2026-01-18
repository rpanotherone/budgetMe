export type Expence = {
  id: string;
  name: string;
  category: string; // categoryId reference
  amount: number;
  createdOn: Date;
  month: number; // 1-12
  year: number;
};

// Initial dummy data
export const expenceData: Expence[] = [
  {
    id: "1",
    name: "Groceries",
    category: "1", // Food categoryId
    amount: 300,
    createdOn: new Date("2025-01-01"),
    month: 1,
    year: 2025,
  },
  {
    id: "2",
    name: "Bus Pass",
    category: "2", // Transport categoryId
    amount: 50,
    createdOn: new Date("2025-01-05"),
    month: 1,
    year: 2025,
  },
];
